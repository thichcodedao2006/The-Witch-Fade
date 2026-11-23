extends Node

## Điều phối cutscene: mỗi lúc một cảnh, khóa điều khiển, trả camera khi xong.
## Cảnh cụ thể (chạy bước nào) nằm ở node Cutscene trong map.

## Priority khi một góc máy cutscene được bật. Phải cao hơn mọi camera gameplay (PlayerPCam = 10).
const CUTSCENE_PRIORITY := 100

var current: Cutscene = null
var _queue: Array[Cutscene] = []
var _focused_pcam: PhantomCamera3D = null


func is_playing() -> bool:
	return current != null

func play(cutscene: Cutscene) -> void:
	if current:
		if not _queue.has(cutscene):
			_queue.append(cutscene)          # đang chiếu cảnh khác: xếp hàng
		return
	current = cutscene
	hold_controls()
	EventBus.cutscene_started.emit(cutscene)
	await cutscene.run_steps()
	_restore_camera()
	_set_controls(true)
	if is_instance_valid(cutscene):
		cutscene.mark_seen()
	EventBus.cutscene_ended.emit(cutscene)
	current = null
	_play_next()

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

func _wait_tween(pcam: PhantomCamera3D) -> void:
	if pcam == null:
		return
	var t := pcam.get_tween_duration()
	if t > 0.0:
		await get_tree().create_timer(t).timeout

func _host() -> PhantomCameraHost:
	var cam := get_viewport().get_camera_3d()
	return cam.get_node_or_null("PhantomCameraHost") as PhantomCameraHost if cam else null
