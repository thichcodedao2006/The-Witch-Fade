# res://scripts/cutscene/steps/knight_open_gate_step.gd
class_name KnightOpenGateStep
extends CutsceneStep

## Kị sĩ canh cổng đi tới trước cổng rồi mở cổng (bật open_flag; FenceGate nghe cờ này để mở).
## Chọn kị sĩ ĐỨNG XA người chơi nhất trong knights = người không đang nói chuyện.
## Mở xong trả điều khiển ngay; kị sĩ tự đi về chỗ cũ ở nền rồi tiếp tục đi tuần.

@export var knights: Array[NPCCharacter] = []
## Điểm đứng trước cổng (phía người chơi).
@export var gate_point: Node3D
## Cổng để quay mặt về phía nó khi mở.
@export var gate: Node3D
@export var open_flag: String = "moc.forest_fence.gate_open"
@export_range(0.0, 3.0, 0.1) var wait_before_open: float = 0.5
## Chờ cổng xoay xong (khớp swing_duration của FenceGate).
@export_range(0.0, 3.0, 0.1) var wait_after_open: float = 0.7
@export_range(1.0, 20.0, 0.5) var max_leg_time: float = 10.0
@export var arrive_distance: float = 0.5


func run() -> void:
	var knight := _pick_knight()
	if knight == null or gate_point == null:
		WorldState.set_flag(open_flag, true)
		return

	var start_pos := knight.global_position
	var saved_fsm: FSM = knight.fsm
	knight.fsm = null
	if knight.interactable:
		knight.interactable.enabled = false
		knight.interactable.hide_interact()

	var speed := knight.data.walk_speed if knight.data else 1.5
	await _walk_leg(knight, gate_point.global_position, speed)

	if is_instance_valid(knight):
		knight.stop_horizontal()
		if gate:
			knight.face_direction(gate.global_position - knight.global_position, true)
		knight.play(knight.anim_idle)
	if wait_before_open > 0.0:
		await get_tree().create_timer(wait_before_open).timeout

	WorldState.set_flag(open_flag, true)
	if wait_after_open > 0.0:
		await get_tree().create_timer(wait_after_open).timeout

	# Không await: cutscene kết thúc, người chơi đi tiếp trong lúc kị sĩ quay về chỗ gác
	_return_home(knight, start_pos, saved_fsm, speed)


func _pick_knight() -> NPCCharacter:
	var player := get_tree().get_first_node_in_group(Constants.Groups.PLAYER) as Node3D
	var best: NPCCharacter = null
	var best_d := -1.0
	for k in knights:
		if k == null or not is_instance_valid(k):
			continue
		var d := k.flat_distance(player.global_position) if player else 0.0
		if d > best_d:
			best_d = d
			best = k
	return best


func _return_home(knight: NPCCharacter, start_pos: Vector3, saved_fsm: FSM, speed: float) -> void:
	await _walk_leg(knight, start_pos, speed)
	if not is_instance_valid(knight):
		return
	knight.stop_horizontal()
	knight.play(knight.anim_idle)
	knight.fsm = saved_fsm
	if knight.fsm != null and knight.fsm.states.has("idle"):
		knight.fsm.change_state(knight.fsm.states.idle)
	if knight.interactable:
		knight.interactable.enabled = true


func _walk_leg(knight: NPCCharacter, dest: Vector3, speed: float) -> void:
	var elapsed := 0.0
	if is_instance_valid(knight):
		knight.play(knight.anim_walk)
	while elapsed < max_leg_time:
		if not is_instance_valid(knight) or not knight.is_inside_tree():
			return
		if knight.move_to_point(dest, speed, arrive_distance):
			return
		await get_tree().physics_frame
		if not is_instance_valid(knight) or not knight.is_inside_tree():
			return
		elapsed += knight.get_physics_process_delta_time()
