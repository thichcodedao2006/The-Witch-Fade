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
## Bật diễn hoạt chuyển cảnh liền mạch (khóa phím, lia/zoom camera, nhân vật tự bước vào cổng + fade).
@export var play_transition_cutscene: bool = false
## Camera PhantomCamera3D lia/zoom về cửa hang khi bước vào (để trống = giữ camera hiện tại).
@export var focus_camera: PhantomCamera3D
## (Tùy chọn) Điểm đầu & điểm cuối để trượt focus_camera theo sau lưng người chơi hướng mặt trước cửa hang.
@export var camera_start_point: Node3D
@export var camera_end_point: Node3D
@export_range(0.2, 4.0, 0.05) var camera_dolly_duration: float = 1.05
## Điểm đích nhân vật tự bước tới (vd. sâu vào miệng hang tối) trong lúc fade.
## Đường cong: thêm Marker3D làm con của điểm này, mỗi con là một chặng tiếp theo (xem WalkPath).
@export var walk_target: Node3D
## Tỉ lệ tốc độ đi bộ trong cutscene (0.68 = đi chậm tự nhiên).
@export_range(0.2, 1.5, 0.05) var walk_speed_scale: float = 0.68
## Thời gian tối đa cho bước đi tự động trước khi cắt cảnh (giây).
@export_range(0.2, 10.0, 0.05) var walk_duration: float = 1.2
## Độ trễ trước khi bắt đầu fade (giây) để thấy rõ nhân vật bước vào vòm hang & camera tiến theo sau lưng.
@export_range(0.0, 3.0, 0.05) var fade_delay: float = 0.42
## Màu phủ màn hình khi chuyển cảnh (đen mặc định, trắng cho lối vào hang ong).
@export var fade_color: Color = Color.BLACK
## Thời gian fade ra trước khi đổi scene (giây).
@export_range(0.1, 2.0, 0.05) var fade_out_time: float = 0.55
## Thời gian fade hiện cảnh ở scene đích (giây).
@export_range(0.1, 2.0, 0.05) var fade_in_time: float = 0.55
## Thời gian tối đa nhân vật tự bước tiếp ở scene đích, tới WalkTarget của điểm xuất hiện (giây).
@export_range(0.2, 10.0, 0.05) var arrival_walk_duration: float = 1.25
## Tên PhantomCamera3D đón nhân vật bước ra ở scene đích (vd. "ExitArrivalCam").
@export var arrival_camera_name: String = ""
@export_range(0.0, 2.0, 0.05) var arrival_camera_hold: float = 0.15
## Tạm tắt collider chắn đáy hầm (vd. TunnelBackCollider / SouthExitStopCollider) để nhân vật đi sâu hẳn vào trong.
@export var disable_collider_on_walk: CollisionShape3D

@export_group("Xác nhận trước khi vào")
## Nếu có vật phẩm này trong túi và chưa bật skip_flag, chạy timeline hỏi trước khi chuyển cảnh.
@export var pre_enter_item: StringName = &""
@export var pre_enter_skip_flag: String = ""
@export var pre_enter_timeline: String = ""

@export_group("Đẩy lùi khi bị khóa")
## Khi cổng chưa mở required_flag (nhưng locked_repel_flag đã bật hoặc để trống): đẩy lùi người chơi và chạy thoại nhắc.
@export var locked_repel_flag: String = ""
@export var locked_repel_timeline: String = ""
@export var locked_repel_point: Node3D
@export var locked_repel_distance: float = 2.6

@export_group("Cờ đánh dấu khi vào")
## Cờ bật khi người chơi thật sự bước qua cổng chuyển cảnh (vd. "moc.hive.entered").
@export var enter_flag: String = ""

var _last_trigger_msec: int = -100000
var _is_transitioning: bool = false
var _cam_dolly_tween: Tween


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

	var now_msec := Time.get_ticks_msec()
	if now_msec - _last_trigger_msec < int(trigger_cooldown * 1000.0):
		return

	if not required_flag.is_empty() and not WorldState.is_set(required_flag):
		if locked_repel_timeline != "" and (locked_repel_flag == "" or WorldState.is_set(locked_repel_flag)):
			_last_trigger_msec = now_msec
			_run_locked_repel(body)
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

	if enter_flag != "":
		WorldState.set_flag(enter_flag, true)

	if play_transition_cutscene:
		_run_transition_cutscene(body)
	else:
		GameManager.change_area.call_deferred(target_scene_path, target_spawn_id)


func _run_locked_repel(body: Node3D) -> void:
	if DialogManager.is_running():
		return
	_is_transitioning = true
	var player := body as PlayerCharacter
	if player != null:
		player.set_controls_enabled(false)
	CutsceneDirector.protect_player(self)

	# Rung nhẹ + chớp tím nhạt giả lập luồng khí nọc từ miệng hang đẩy lùi
	get_tree().call_group(Constants.Groups.CAMERA_RIG, "shake", 0.24, 0.32)
	ScreenFX.flash(0.32, 0.35, Color(0.72, 0.38, 0.92))

	var repel_pos: Vector3
	if locked_repel_point != null:
		repel_pos = locked_repel_point.global_position
	else:
		var out_dir := global_transform.basis.z
		out_dir.y = 0.0
		out_dir = out_dir.normalized() if out_dir.length_squared() > 0.01 else Vector3.BACK
		repel_pos = body.global_position + out_dir * locked_repel_distance

	if player != null:
		await player.walk_to_point(repel_pos, 0.95, 0.65, 0.25)
		if is_instance_valid(player):
			player.clear_scripted_move()

	if is_instance_valid(self) and is_inside_tree():
		DialogManager.start(locked_repel_timeline)
		while DialogManager.is_running():
			var finished: String = await DialogManager.dialog_ended
			if finished == locked_repel_timeline:
				break

	if is_instance_valid(player):
		player.set_controls_enabled(true)
	CutsceneDirector.unprotect_player(self)
	_is_transitioning = false


func _run_transition_cutscene(body: Node3D) -> void:
	_is_transitioning = true
	var player := body as PlayerCharacter
	if player != null:
		player.set_controls_enabled(false)
	CutsceneDirector.protect_player(self)
	CutsceneDirector.hide_hud(self)

	if disable_collider_on_walk != null:
		disable_collider_on_walk.set_deferred("disabled", true)

	if focus_camera != null:
		if camera_start_point != null:
			focus_camera.global_transform = camera_start_point.global_transform.orthonormalized()
		focus_camera.priority = CutsceneDirector.CUTSCENE_PRIORITY
		if camera_end_point != null:
			if _cam_dolly_tween and _cam_dolly_tween.is_valid():
				_cam_dolly_tween.kill()
			var start_xf := focus_camera.global_transform.orthonormalized()
			var end_xf := camera_end_point.global_transform.orthonormalized()
			_cam_dolly_tween = focus_camera.create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
			_cam_dolly_tween.tween_method(
				func(t: float) -> void:
					if is_instance_valid(focus_camera):
						focus_camera.global_transform = start_xf.interpolate_with(end_xf, t),
				0.0, 1.0, maxf(camera_dolly_duration, 0.05)
			)

	if player != null and walk_target != null:
		WalkPath.walk(player, walk_target, walk_speed_scale, walk_duration, 0.25)

	if fade_delay > 0.0:
		await get_tree().create_timer(fade_delay).timeout
		if not is_instance_valid(self) or not is_inside_tree():
			CutsceneDirector.unprotect_player(self)
			CutsceneDirector.show_hud(self)
			return

	await GameManager.fade_to(1.0, fade_out_time, fade_color)

	if _cam_dolly_tween and _cam_dolly_tween.is_valid():
		_cam_dolly_tween.kill()
	if is_instance_valid(player):
		player.clear_scripted_move()
	if is_instance_valid(focus_camera):
		focus_camera.priority = 0
	CutsceneDirector.unprotect_player(self)
	# Chuyển quyền giữ ẩn HUD sang GameManager trước khi thả khóa cục bộ để HUD không nhấp nháy giữa 2 scene
	CutsceneDirector.hide_hud(GameManager)
	CutsceneDirector.show_hud(self)

	GameManager.change_area.call_deferred(target_scene_path, target_spawn_id, {
		"skip_fade_out": true,
		"fade_color": fade_color,
		"fade_in_time": fade_in_time,
		"arrival_walk_speed": walk_speed_scale,
		"arrival_walk_duration": arrival_walk_duration,
		"arrival_camera": arrival_camera_name,
		"arrival_camera_hold": arrival_camera_hold,
		"hide_hud": true,
	})

