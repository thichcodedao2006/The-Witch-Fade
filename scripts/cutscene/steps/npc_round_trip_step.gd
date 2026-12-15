# res://scripts/cutscene/steps/npc_round_trip_step.gd
class_name NPCRoundTripStep
extends CutsceneStep

## Cho một NPC chạy/đi tới target_point, dừng lại một nhịp (vd. xác nhận thư trong thành)
## rồi quay trở về đúng vị trí ban đầu.

@export var npc: NPCCharacter
@export var target_point: Node3D
## Các điểm trung gian đi qua theo thứ tự ở lượt đi (và đi ngược lại ở lượt về),
@export var waypoints: Array[Node3D] = []
@export var use_run_speed: bool = true
@export_range(0.0, 5.0, 0.1) var wait_at_target: float = 0.9
@export_range(1.0, 15.0, 0.5) var max_leg_time: float = 6.0
@export var arrive_distance: float = 0.7
## Hướng mặt sau khi quay về vị trí gác (để trống = giữ nguyên hướng hiện tại).
@export var face_direction_after: String = ""


func run() -> void:
	if npc == null or not is_instance_valid(npc) or target_point == null:
		return

	var start_pos: Vector3 = npc.global_position
	var saved_fsm: FSM = npc.fsm
	npc.fsm = null
	if npc.interactable:
		npc.interactable.enabled = false
		npc.interactable.hide_interact()

	var speed: float = 3.5 if use_run_speed else 1.8
	if npc.data != null:
		speed = npc.data.run_speed if use_run_speed else npc.data.walk_speed
	var move_anim: String = npc.anim_run if use_run_speed else npc.anim_walk

	# Lượt đi: đi qua các waypoint trung gian (nếu có) rồi tới điểm xác nhận
	var wp_arrive := minf(arrive_distance, 0.25)
	for wp in waypoints:
		if wp != null and is_instance_valid(wp):
			await _walk_leg(wp.global_position, speed, move_anim, wp_arrive)
	await _walk_leg(target_point.global_position, speed, move_anim, arrive_distance)

	# Dừng một nhịp ở điểm xác nhận
	if is_instance_valid(npc):
		npc.stop_horizontal()
		npc.play(npc.anim_idle)
	if wait_at_target > 0.0:
		await get_tree().create_timer(wait_at_target).timeout

	# Lượt về: đi ngược lại các waypoint rồi về vị trí ban đầu
	for i in range(waypoints.size() - 1, -1, -1):
		var wp := waypoints[i]
		if wp != null and is_instance_valid(wp):
			await _walk_leg(wp.global_position, speed, move_anim, wp_arrive)
	await _walk_leg(start_pos, speed, move_anim, arrive_distance)

	if is_instance_valid(npc):
		npc.stop_horizontal()
		if face_direction_after != "":
			npc.change_direction(face_direction_after)
		npc.play(npc.anim_idle)
		npc.fsm = saved_fsm
		if npc.fsm != null and npc.fsm.states.has("idle"):
			npc.fsm.change_state(npc.fsm.states.idle)
		if npc.interactable:
			npc.interactable.enabled = true


func _walk_leg(dest: Vector3, speed: float, move_anim: String, tol: float = arrive_distance) -> void:
	var elapsed: float = 0.0
	if is_instance_valid(npc):
		npc.play(move_anim)
	while elapsed < max_leg_time:
		if not is_instance_valid(npc) or not npc.is_inside_tree():
			return
		var arrived: bool = npc.move_to_point(dest, speed, tol)
		if arrived:
			return
		await get_tree().physics_frame
		if not is_instance_valid(npc) or not npc.is_inside_tree():
			return
		elapsed += npc.get_physics_process_delta_time()
