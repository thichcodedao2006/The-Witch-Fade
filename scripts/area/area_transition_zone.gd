# res://scripts/area/area_transition_zone.gd
class_name AreaTransitionZone
extends Area3D

## Vùng chuyển cảnh khi người chơi bước vào (cổng hang, cửa tổ ong, lối vào dungeon...).
## Thiết lập: Collision Layer trống (0), Collision Mask = layer 2 (player).
## Gán target_scene_path và target_spawn_id trong Inspector khi Scene đích đã sẵn sàng.

## Phát ra mỗi khi người chơi kích hoạt cổng, kể cả khi chưa gán target_scene_path
## (hữu ích để gắn cutscene, hiệu ứng riêng hoặc kiểm thử trước khi có Scene đích).
signal transition_requested(target_scene_path: String, target_spawn_id: String, body: Node3D)

## Đường dẫn tới Scene đích (vd. "res://levels/level1/beehive_interior.tscn").
@export_file("*.tscn") var target_scene_path: String = ""
## Tên Marker3D bên trong node SpawnPoints của Scene đích.
@export var target_spawn_id: String = "Default"
## Bật/tắt cổng. Có thể tắt khi đang khóa theo nhiệm vụ.
@export var enabled: bool = true
## Cờ WorldState bắt buộc phải bật trước khi cho phép đi vào (để trống = luôn mở).
@export var required_flag: String = ""
## Thời gian chờ tối thiểu (giây) giữa 2 lần kích hoạt để tránh gọi trùng.
@export_range(0.0, 5.0, 0.1) var trigger_cooldown: float = 1.0

@export_group("Cutscene chuyển cảnh")
## Bật diễn hoạt chuyển cảnh liền mạch (khóa phím, lia/zoom camera, nhân vật tự bước vào cổng + fade đen).
@export var play_transition_cutscene: bool = false
## Camera PhantomCamera3D lia/zoom về cửa hang khi bước vào (để trống = giữ camera hiện tại).
@export var focus_camera: PhantomCamera3D
## Điểm đích nhân vật tự bước tới (vd. sâu vào miệng hang tối) trong lúc fade đen.
@export var walk_target: Node3D
## Tỉ lệ tốc độ đi bộ trong cutscene (0.68 = đi chậm tự nhiên).
@export_range(0.2, 1.5, 0.05) var walk_speed_scale: float = 0.68
## Thời gian tối đa cho bước đi tự động trước khi cắt cảnh (giây).
@export_range(0.2, 4.0, 0.05) var walk_duration: float = 1.2
## Độ trễ trước khi bắt đầu fade đen (giây) để thấy rõ nhân vật bước vào vòm hang & camera zoom.
@export_range(0.0, 3.0, 0.05) var fade_delay: float = 0.42
## Thời gian fade đen trước khi đổi scene (giây).
@export_range(0.1, 2.0, 0.05) var fade_out_time: float = 0.55
## Thời gian fade sáng ở scene đích (giây).
@export_range(0.1, 2.0, 0.05) var fade_in_time: float = 0.55
## Tạm tắt collider chắn đáy hầm (vd. TunnelBackCollider / SouthExitStopCollider) để nhân vật đi sâu hẳn vào trong.
@export var disable_collider_on_walk: CollisionShape3D

@export_group("Xác nhận trước khi vào")
## Nếu có vật phẩm này trong túi và chưa bật skip_flag, chạy timeline hỏi trước khi chuyển cảnh.
@export var pre_enter_item: StringName = &""
@export var pre_enter_skip_flag: String = ""
@export var pre_enter_timeline: String = ""

var _last_trigger_msec: int = -100000
var _is_transitioning: bool = false


func _ready() -> void:
	monitoring = true
	monitorable = false
	body_entered.connect(_on_body_entered)


func _on_body_entered(body: Node3D) -> void:
	if not enabled or _is_transitioning or GameManager.is_changing_area():
		return
	if CutsceneDirector.is_playing():
		return
	if not body.is_in_group(Constants.Groups.PLAYER):
		return
	if not required_flag.is_empty() and not WorldState.is_set(required_flag):
		return

	var now_msec := Time.get_ticks_msec()
	if now_msec - _last_trigger_msec < int(trigger_cooldown * 1000.0):
		return
	_last_trigger_msec = now_msec

	transition_requested.emit(target_scene_path, target_spawn_id, body)

	if target_scene_path.is_empty():
		push_warning("AreaTransitionZone '%s': chưa gán target_scene_path." % name)
		return
	if not ResourceLoader.exists(target_scene_path):
		push_error("AreaTransitionZone '%s': không tìm thấy scene '%s'." % [name, target_scene_path])
		return

	if pre_enter_timeline != "" and pre_enter_item != &"" \
			and (pre_enter_skip_flag == "" or not WorldState.is_set(pre_enter_skip_flag)):
		var inv := ItemInventory.of_player(get_tree())
		if inv and inv.has(pre_enter_item) and not DialogManager.is_running():
			_is_transitioning = true
			DialogManager.start(pre_enter_timeline)
			while DialogManager.is_running():
				var finished: String = await DialogManager.dialog_ended
				if finished == pre_enter_timeline:
					break
			if not is_instance_valid(self) or not is_inside_tree():
				return
			_is_transitioning = false

	if play_transition_cutscene:
		_run_transition_cutscene(body)
	else:
		GameManager.change_area.call_deferred(target_scene_path, target_spawn_id)


func _run_transition_cutscene(body: Node3D) -> void:
	_is_transitioning = true
	var player := body as PlayerCharacter
	if player != null:
		player.set_controls_enabled(false)
	CutsceneDirector.protect_player(self)

	if disable_collider_on_walk != null:
		disable_collider_on_walk.set_deferred("disabled", true)

	if focus_camera != null:
		focus_camera.priority = CutsceneDirector.CUTSCENE_PRIORITY

	if player != null and walk_target != null:
		_drive_player_walk(player, walk_target.global_position)

	if fade_delay > 0.0:
		await get_tree().create_timer(fade_delay).timeout
		if not is_instance_valid(self) or not is_inside_tree():
			CutsceneDirector.unprotect_player(self)
			return

	await GameManager.fade_to(1.0, fade_out_time)

	if is_instance_valid(player):
		player.clear_scripted_move()
	if is_instance_valid(focus_camera):
		focus_camera.priority = 0
	CutsceneDirector.unprotect_player(self)

	GameManager.change_area.call_deferred(target_scene_path, target_spawn_id, {
		"skip_fade_out": true,
		"fade_in_time": fade_in_time,
		"arrival_walk_speed": walk_speed_scale,
	})


func _drive_player_walk(player: PlayerCharacter, target_pos: Vector3) -> void:
	await player.walk_to_point(target_pos, walk_speed_scale, walk_duration, 0.25)
