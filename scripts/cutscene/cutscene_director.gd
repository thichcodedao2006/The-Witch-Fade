extends Node

## Điều phối cutscene: mỗi lúc một cảnh, khóa điều khiển, trả camera khi xong.
## Cảnh cụ thể (chạy bước nào) nằm ở node Cutscene trong map.

## Priority khi một góc máy cutscene được bật. Phải cao hơn mọi camera gameplay (PlayerPCam = 10).
const CUTSCENE_PRIORITY := 100

signal world_hold_changed(held: bool)
signal player_protection_changed(on: bool)
signal hud_hidden_changed(hidden: bool)
## Một cutscene vừa chiếm camera (true) hoặc đã trả xong về camera chơi (false).
signal camera_focus_changed(on: bool)

var current: Cutscene = null
var _queue: Array[Cutscene] = []
var _focused_pcam: PhantomCamera3D = null
## Ai đang giữ thế giới (instance_id → true). Rỗng = thế giới chạy bình thường.
var _holders: Dictionary = {}
## Ai đang bảo vệ người chơi (instance_id → true).
var _protectors: Dictionary = {}
## Ai đang yêu cầu ẩn HUD (instance_id → true). Chỉ hiện lại HUD khi rỗng hoàn toàn.
var _hud_hiders: Dictionary = {}


func is_playing() -> bool:
	return current != null

func play(cutscene: Cutscene) -> void:
	if current:
		if not _queue.has(cutscene):
			_queue.append(cutscene)
		return
	current = cutscene
	hold_controls()
	if cutscene.hides_hud:
		hide_hud(cutscene)
	match cutscene.world_mode:
		Cutscene.WorldMode.IGNORE_PLAYER:
			protect_player(cutscene)
		Cutscene.WorldMode.FREEZE:
			hold_world(cutscene)
			protect_player(cutscene)
	EventBus.cutscene_started.emit(cutscene)
	await cutscene.run_steps()
	if _focused_pcam:
		await release_camera()
	else:
		_restore_camera()
	_set_controls(true)
	if is_instance_valid(cutscene):
		cutscene.mark_seen()
	EventBus.cutscene_ended.emit(cutscene)
	current = null
	_play_next()                                 # cảnh kế (nếu có) giữ trước…
	show_hud(cutscene)
	release_world(cutscene)
	unprotect_player(cutscene)

## Bước nào lỡ mở khóa (vd. hết thoại) thì gọi lại để giữ người chơi đứng yên.
func hold_controls() -> void:
	_set_controls(false)

func _play_next() -> void:
	while not _queue.is_empty():
		var next: Cutscene = _queue.pop_front()
		if is_instance_valid(next):
			play(next)
			return

func _restore_camera() -> void:
	if _focused_pcam:
		_focused_pcam.priority = 0        # cảnh quên lia về: trả ngay, host tự tween về người chơi
		_focused_pcam = null
		camera_focus_changed.emit(false)

func _set_controls(on: bool) -> void:
	var player := get_tree().get_first_node_in_group(Constants.Groups.PLAYER)
	if player and player.has_method("set_controls_enabled"):
		player.set_controls_enabled(on)

## Chuyển sang góc máy pcam và chờ lia xong (thời gian = tween_resource của pcam).
func focus_camera(pcam: PhantomCamera3D) -> void:
	if pcam == null:
		push_warning("CutsceneDirector.focus_camera: pcam null")
		return
	if _focused_pcam and _focused_pcam != pcam:
		_focused_pcam.priority = 0
	_focused_pcam = pcam
	pcam.priority = CUTSCENE_PRIORITY
	camera_focus_changed.emit(true)
	await _wait_tween(pcam)

## Trả về camera gameplay và chờ lia xong (thời gian = tween_resource của camera nhận lại).
func release_camera() -> void:
	if _focused_pcam == null:
		return
	_focused_pcam.priority = 0
	_focused_pcam = null
	await get_tree().process_frame               # host chọn lại camera ưu tiên cao nhất
	var host := _host()
	if host:
		await _wait_tween(host.get_active_pcam() as PhantomCamera3D)
	if _focused_pcam == null:                    # trong lúc lia về chưa có cảnh khác chiếm lại
		camera_focus_changed.emit(false)

func _wait_tween(pcam: PhantomCamera3D) -> void:
	if pcam == null:
		return
	var t := pcam.get_tween_duration()
	if t > 0.0:
		await get_tree().create_timer(t).timeout

func _host() -> PhantomCameraHost:
	var cam := get_viewport().get_camera_3d()
	return cam.get_node_or_null("PhantomCameraHost") as PhantomCameraHost if cam else null

## Dừng mọi node trong group WORLD_HOLD (quái, đạn…). by: ai yêu cầu, để nhả đúng người.
func hold_world(by: Object) -> void:
	var id := by.get_instance_id()
	if _holders.has(id):
		return
	_holders[id] = true
	if _holders.size() == 1:
		_apply_world_hold(true)

func release_world(by: Object) -> void:
	if not _holders.erase(by.get_instance_id()):
		return
	if _holders.is_empty():
		_apply_world_hold(false)

func is_world_held() -> bool:
	return not _holders.is_empty()

## Node sinh ra giữa lúc đang giữ (đạn, quái spawn) gọi hàm này trong _ready() để đứng hình luôn.
func join_world_hold(n: Node) -> void:
	n.add_to_group(Constants.Groups.WORLD_HOLD)
	if is_world_held():
		_set_node_held(n, true)

func _apply_world_hold(on: bool) -> void:
	for n in get_tree().get_nodes_in_group(Constants.Groups.WORLD_HOLD):
		_set_node_held(n, on)
	world_hold_changed.emit(on)

## Node có set_held() (quái) tự xử lý. Node khác: lưu process_mode cũ rồi tắt.
func _set_node_held(n: Node, on: bool) -> void:
	if n.has_method("set_held"):
		n.set_held(on)
	elif on:
		if not n.has_meta(&"_hold_prev_mode"):
			n.set_meta(&"_hold_prev_mode", n.process_mode)
		n.process_mode = Node.PROCESS_MODE_DISABLED
	elif n.has_meta(&"_hold_prev_mode"):
		n.process_mode = n.get_meta(&"_hold_prev_mode")
		n.remove_meta(&"_hold_prev_mode")

## Quái bỏ qua người chơi, người chơi không nhận sát thương. Đếm người giữ như hold_world.
func protect_player(by: Object) -> void:
	var id := by.get_instance_id()
	if _protectors.has(id):
		return
	_protectors[id] = true
	if _protectors.size() == 1:
		player_protection_changed.emit(true)

func unprotect_player(by: Object) -> void:
	if not _protectors.erase(by.get_instance_id()):
		return
	if _protectors.is_empty():
		player_protection_changed.emit(false)

func is_player_protected() -> bool:
	return not _protectors.is_empty()

## Ẩn HUD toàn cục theo bộ đếm (cutscene, chuyển cảnh). Chỉ hiện lại khi mọi bên đều gọi show_hud().
func hide_hud(by: Object) -> void:
	var id := by.get_instance_id()
	if _hud_hiders.has(id):
		return
	_hud_hiders[id] = true
	if _hud_hiders.size() == 1:
		hud_hidden_changed.emit(true)

func show_hud(by: Object) -> void:
	if not _hud_hiders.erase(by.get_instance_id()):
		return
	if _hud_hiders.is_empty():
		hud_hidden_changed.emit(false)

func is_hud_hidden() -> bool:
	return not _hud_hiders.is_empty()
