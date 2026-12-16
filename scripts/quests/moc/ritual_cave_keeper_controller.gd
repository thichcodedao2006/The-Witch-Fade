class_name RitualCaveKeeperController
extends Node3D

## Điều phối vị trí và di chuyển của Người giữ lễ bên trong Hang động (MQ-MOC-06A → MQ-MOC-06C):
## - Trước khi mở cửa cổ: ngồi/đứng gần đống lửa Khoang 1 (KeeperHideoutPoint).
## - Khi Cánh cửa cổ mở: tiến vào đứng chờ sẵn cạnh Giếng Thiêng (KeeperWellPoint) để giao MQ-MOC-06C ngay tại chỗ.
## - Sau khi giao xong MQ-MOC-06C (bật cờ moc.keeper.at_shrine): đi ra khỏi màn hình về phía cửa hang rồi ẩn hẳn.
##   Lần tải lại hang sau đó: ông đã ở trên Miếu thờ nên không còn xuất hiện trong hang.

@export var keeper_npc: NPCCharacter
@export var hideout_point: Marker3D
@export var well_point: Marker3D
@export var leave_exit_point: Marker3D
@export var door_puzzle: Node3D
@export var door_opened_flag: String = "moc.cave.door_opened"
@export var at_shrine_flag: String = "moc.keeper.at_shrine"
@export var start_06c_timeline: String = "ritual_keeper_06c_start"
@export_group("Ghế ngồi Khoang 1")
## Đặt Người giữ lễ ngồi đúng lên chiếc ghế đẩu gỗ cạnh đống lửa Khoang 1 (mesh tại (-3.25, 0.24, 7.35), cao 0.48 m).
## Tắt nếu muốn dùng nguyên tọa độ của hideout_point.
@export var use_stool_seat: bool = true
@export var stool_seat_position: Vector3 = Vector3(-3.25, 0.30, 7.50)
@export var stool_seat_direction: String = "down_right"

var _moving_to_well: bool = false
var _leaving_cave: bool = false


func _ready() -> void:
	if keeper_npc == null:
		return

	if at_shrine_flag != "" and WorldState.is_set(at_shrine_flag):
		keeper_npc.queue_free()
		return

	if door_opened_flag != "" and WorldState.is_set(door_opened_flag):
		_place_at_well_immediate()
	else:
		_place_at_hideout_immediate()

	if door_puzzle != null and door_puzzle.has_signal(&"door_opened"):
		if not door_puzzle.is_connected(&"door_opened", _on_door_opened):
			door_puzzle.connect(&"door_opened", _on_door_opened)

	if not EventBus.flag_changed.is_connected(_on_flag_changed):
		EventBus.flag_changed.connect(_on_flag_changed)
	if not DialogManager.dialog_ended.is_connected(_on_dialog_ended):
		DialogManager.dialog_ended.connect(_on_dialog_ended)


func _place_at_hideout_immediate() -> void:
	var seat_pos: Vector3
	if use_stool_seat:
		seat_pos = stool_seat_position
	elif hideout_point != null:
		seat_pos = hideout_point.global_position
	else:
		seat_pos = keeper_npc.global_position
	# Tắt trọng lực trong lúc ngồi trên ghế đẩu (ghế không có collider riêng) để không tụt xuống sàn.
	keeper_npc.gravity_enabled = not use_stool_seat
	keeper_npc.velocity = Vector3.ZERO
	keeper_npc.global_position = seat_pos
	keeper_npc.home_position = seat_pos
	if keeper_npc.has_method("reset_physics_interpolation"):
		keeper_npc.reset_physics_interpolation()
	keeper_npc.anim_idle = "sit"
	keeper_npc.change_direction(stool_seat_direction if stool_seat_direction != "" else "down_right")
	keeper_npc.play("sit")


func _place_at_well_immediate() -> void:
	keeper_npc.gravity_enabled = true
	if well_point != null:
		keeper_npc.global_position = well_point.global_position
		keeper_npc.home_position = well_point.global_position
	keeper_npc.anim_idle = "idle"
	keeper_npc.change_direction("down_right")
	keeper_npc.play("idle")


func _on_door_opened() -> void:
	_move_keeper_to_well()


func _on_flag_changed(flag: String, value: Variant) -> void:
	if flag == door_opened_flag and bool(value):
		_move_keeper_to_well()


func _move_keeper_to_well() -> void:
	if _moving_to_well or _leaving_cave or keeper_npc == null or not is_instance_valid(keeper_npc):
		return
	if well_point == null:
		return
	_moving_to_well = true
	keeper_npc.gravity_enabled = true
	keeper_npc.anim_idle = "idle"
	# Chờ cánh cửa hạ xuống hẳn rồi đưa ông bước vào mật thất chờ sẵn cạnh Giếng Thiêng
	await get_tree().create_timer(1.85).timeout
	if not is_inside_tree() or not is_instance_valid(keeper_npc) or _leaving_cave:
		return

	var target_pos: Vector3 = well_point.global_position
	# Bước xuống khỏi ghế (né đống lửa) → qua khung cửa (0, 0.05, -15.6) → cạnh Giếng Thiêng (-2.6, 0.05, -22.6)
	var waypoints: Array[Vector3] = [
		Vector3(-2.1, target_pos.y, 7.6),
		Vector3(0.0, target_pos.y, -11.0),
		Vector3(0.0, target_pos.y, -17.5),
		target_pos,
	]
	if keeper_npc.global_position.z < -12.0:
		waypoints = [target_pos]

	for wp in waypoints:
		if not is_instance_valid(keeper_npc) or _leaving_cave:
			return
		var dist: float = keeper_npc.global_position.distance_to(wp)
		if dist < 0.2:
			continue
		keeper_npc.face_direction(wp - keeper_npc.global_position, true)
		keeper_npc.play("walk")
		var dur: float = clampf(dist / 4.2, 0.35, 2.2)
		var tw := create_tween()
		tw.tween_property(keeper_npc, "global_position", wp, dur).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		await tw.finished
		if not is_inside_tree() or not is_instance_valid(keeper_npc) or _leaving_cave:
			return

	keeper_npc.home_position = target_pos
	keeper_npc.change_direction("down_right")
	keeper_npc.play("idle")


func _on_dialog_ended(timeline: String) -> void:
	if timeline != start_06c_timeline:
		return
	if _leaving_cave or keeper_npc == null or not is_instance_valid(keeper_npc):
		return
	if at_shrine_flag != "" and not WorldState.is_set(at_shrine_flag):
		return
	_start_leave_cave()


func _start_leave_cave() -> void:
	_leaving_cave = true
	keeper_npc.anim_idle = "idle"
	if keeper_npc.interactable != null:
		keeper_npc.interactable.enabled = false
		keeper_npc.interactable.hide_interact()

	var exit_pos: Vector3 = leave_exit_point.global_position if leave_exit_point != null else Vector3(0.0, 0.05, 19.5)
	# Đi ra khỏi tầm nhìn người chơi (về phía cửa hang +Z) rồi biến mất
	var walk_pts: Array[Vector3] = [
		Vector3(0.0, exit_pos.y, -15.6),
		Vector3(0.0, exit_pos.y, -5.0),
		exit_pos,
	]
	for wp in walk_pts:
		if not is_instance_valid(keeper_npc):
			return
		var dist: float = keeper_npc.global_position.distance_to(wp)
		if dist < 0.25:
			continue
		keeper_npc.face_direction(wp - keeper_npc.global_position, true)
		keeper_npc.play("walk")
		var dur: float = clampf(dist / 3.4, 0.4, 3.0)
		var tw := create_tween()
		tw.tween_property(keeper_npc, "global_position", wp, dur).set_trans(Tween.TRANS_LINEAR)
		await tw.finished
		if not is_inside_tree() or not is_instance_valid(keeper_npc):
			return
		# Khi đã đi khuất hẳn về phía Nam (cách người chơi > 11 m), có thể ẩn ngay
		var pl := get_tree().get_first_node_in_group(Constants.Groups.PLAYER) as Node3D
		if pl != null and keeper_npc.global_position.distance_to(pl.global_position) > 12.0:
			break

	if is_instance_valid(keeper_npc):
		keeper_npc.queue_free()
