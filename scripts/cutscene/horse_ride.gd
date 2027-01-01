class_name HorseRide
extends Cutscene

## Cưỡi ngựa sang làng kia: người chơi lại gần ngựa, leo lên, ngựa phi theo đường ra khỏi màn hình, màn hình tối,
## sáng lại ở làng kia lúc đang xuống ngựa. Người chơi không điều khiển ngựa.
## Mỗi làng một con ngựa: con chở người chơi tự phi về làng của nó, con ở làng kia không bị đụng tới.
## Người nuôi ngựa bật trigger_flag trong thoại; cờ tự tắt nên đi bao nhiêu lần cũng được (đặt once = false).
## Khi mọi blockers đã bị phá thì bật road_flag: thoại mời cưỡi ngựa chỉ hiện từ lúc đó.

## Chỗ người đứng khi lên / xuống ngựa: bên trái, hơi lùi về phía đuôi (đo từ sheet new_witch_mount / dismount
## ở pixel_size của horse.tscn; đổi cỡ ngựa thì đổi theo).
const STAND_SIDE := 0.78
const STAND_BACK := 0.25
## Khoảng cách giữa người và ngựa đủ để bật lại va chạm mà không đẩy nhau.
const CLEAR_DISTANCE := 1.5

@export_group("Cưỡi ngựa")
@export var horse: NPCCharacter
@export var keeper: NPCCharacter
## Chỗ lên ngựa (mũi tên xanh dương = hướng mặt ngựa). Đặt làm con của ngựa để đi theo khi kéo ngựa trong map.
@export var depart: Node3D
## Đường phi ra khỏi làng: marker này rồi tới các Marker3D con, từ trên xuống.
@export var road: Node3D
## Chỗ xuống ngựa ở làng kia, và đường ngựa phi ra khỏi làng đó để về nhà.
@export var arrival: Node3D
@export var arrival_road: Node3D
@export var gather_speed := 2.6
@export var gallop_speed := 8.0
## Quá lâu mà ngựa hoặc người chưa tới chỗ lên ngựa thì cứ lên luôn (giây).
@export var max_gather_time := 7.0
@export var max_gallop_time := 8.0
@export var fade_time := 0.5
## Thả người chơi xuống xong thì đứng lại chừng này giây rồi mới phi về.
@export var rest_before_return := 0.8

@export_group("Đường thông")
@export var blockers: Array[DestructibleObstacle] = []
@export var road_flag := "moc.bridge.open"

var _logs: Array[DestructibleObstacle] = []
## Ngựa đang trên đường về nhà sau khi chở người chơi.
var _returning := false

func _ready() -> void:
	super._ready()
	_watch_road.call_deferred()                  # chờ cây đã bị phá từ save cũ tự biến mất

func _watch_road() -> void:
	_logs = blockers.filter(func(b): return is_instance_valid(b) and not b.is_queued_for_deletion())
	for b in _logs:
		b.destroyed.connect(_on_log_destroyed)
	_open_road_if_clear()

func _on_log_destroyed(b: DestructibleObstacle) -> void:
	_logs.erase(b)
	_open_road_if_clear()

func _open_road_if_clear() -> void:
	if _logs.is_empty():
		WorldState.set_flag(road_flag, true)

func _on_flag_changed(flag: String, value: Variant) -> void:
	if flag == trigger_flag and value:
		WorldState.set_flag(trigger_flag, false)
		CutsceneDirector.play(self)

func run_steps() -> void:
	while DialogManager.is_running():
		await DialogManager.dialog_ended
	CutsceneDirector.hold_controls()             # DialogManager vừa mở khóa
	var player := get_tree().get_first_node_in_group(Constants.Groups.PLAYER) as PlayerCharacter
	if player == null:
		push_warning("%s: không tìm thấy Player" % name)
		return
	while _returning:
		await get_tree().physics_frame
	player.add_collision_exception_with(horse)
	player.add_collision_exception_with(keeper)
	var fsm := _take(horse)

	await _gather(player)
	await _play_rider("rider/mount", player)
	horse.play("rider/ride_gallop")
	await _gallop_away(road)
	await GameManager.fade_to(1.0, fade_time)
	await _arrive(player)
	_return_home(fsm)                            # không chờ: trả điều khiển ngay trong lúc ngựa phi về
	_restore_collisions(player)

# =================== Từng đoạn ===================

## Ngựa ra chỗ lên ngựa, người chơi đi tới bên trái nó; ai tới trước thì đứng chờ.
func _gather(player: PlayerCharacter) -> void:
	var spot := depart.global_position
	var walk := {"done": false}
	_walk_player(player, _stand_point(depart), walk)
	horse.play(horse.anim_walk)
	var horse_ready := false
	var time := 0.0
	while time < max_gather_time and not (horse_ready and walk.done):
		if not horse_ready and horse.move_to_point(spot, gather_speed, 0.15):
			horse_ready = true
			_face(horse, depart)
		await get_tree().physics_frame
		time += get_physics_process_delta_time()
	horse.stop_moving()
	_face(horse, depart)
	player.clear_scripted_move()

func _walk_player(player: PlayerCharacter, to: Vector3, state: Dictionary) -> void:
	var path := _path_around(player.global_position, to)
	for i in path.size():
		await player.walk_to_point(path[i], 0.6, max_gather_time * 0.5, 0.15, i == path.size() - 1)
	state.done = true

## Đường thẳng bị vật cản (vd. máng nước) chặn thì thêm một điểm vòng sang bên.
func _path_around(from: Vector3, to: Vector3) -> PackedVector3Array:
	var side := (to - from).cross(Vector3.UP).normalized()
	if _is_clear(from, to):
		return [to]
	for distance: float in [1.5, 2.5, 3.5]:
		for s: float in [1.0, -1.0]:
			for t: float in [0.3, 0.6]:
				var mid := from.lerp(to, t) + side * distance * s
				if _is_clear(from, mid) and _is_clear(mid, to):
					return [mid, to]
	return [to]

func _is_clear(from: Vector3, to: Vector3) -> bool:
	var up := Vector3.UP * 0.6
	var side := (to - from).cross(Vector3.UP).normalized() * 0.4     # bề ngang người chơi
	var space := horse.get_world_3d().direct_space_state
	for offset: Vector3 in [side, -side]:
		if not space.intersect_ray(PhysicsRayQueryParameters3D.create(from + up + offset, to + up + offset, 1)).is_empty():
			return false
	return true

## Thay sprite người chơi bằng người trên ngựa rồi chờ hết animation lên ngựa.
func _play_rider(anim: String, player: PlayerCharacter) -> void:
	horse.play(anim)
	await _wait_applied()
	horse.get_node("Rider").show()
	player.hide()
	await get_tree().create_timer(horse.get_animation_length(anim)).timeout

## Phi dọc theo path_root tới khi khuất màn hình. Bắt đầu từ điểm gần ngựa nhất.
func _gallop_away(path_root: Node3D) -> void:
	var points := WalkPath.points(path_root)
	var first := 0
	for i in points.size():
		if horse.flat_distance(points[i]) < horse.flat_distance(points[first]):
			first = i
	var time := 0.0
	for point in points.slice(first):
		while not horse.move_to_point(point, gallop_speed, 0.8):
			await get_tree().physics_frame
			time += get_physics_process_delta_time()
			if time > max_gallop_time or _is_off_screen(horse):
				return

func _arrive(player: PlayerCharacter) -> void:
	_put(horse, arrival.global_position)
	_face(horse, arrival)
	GameManager.teleport_player(_stand_point(arrival))
	player.change_direction(BaseCharacter.direction_to(Vector3.ZERO, arrival.global_basis.z))
	horse.play("rider/dismount")
	await _wait_applied()
	horse.anim_player.pause()                    # giữ dáng trên yên tới khi màn hình sáng
	await GameManager.fade_to(0.0, fade_time)
	horse.anim_player.play()
	await get_tree().create_timer(horse.get_animation_length("rider/dismount")).timeout
	player.show()
	horse.get_node("Rider").hide()

## Ngựa quay đầu phi ra khỏi làng, khuất hẳn thì về đứng ở nhà và sinh hoạt tiếp.
func _return_home(fsm: FSM) -> void:
	_returning = true
	horse.play(horse.anim_idle)
	await get_tree().create_timer(rest_before_return).timeout
	horse.play(horse.anim_run)
	await _gallop_away(arrival_road)
	_put(horse, horse.home_position)
	_give_back(horse, fsm)
	_returning = false

# =================== Dùng chung ===================

## Tạm lấy ngựa khỏi lịch sinh hoạt. Trả về FSM để _give_back() gắn lại.
func _take(h: NPCCharacter) -> FSM:
	var fsm := h.fsm
	h.set_asleep(false)
	h.fsm = null
	h.stop_moving()
	return fsm

func _give_back(h: NPCCharacter, fsm: FSM) -> void:
	h.stop_moving()
	h.play(h.anim_idle)
	h.fsm = fsm
	fsm.change_state(fsm.states.idle)

func _put(h: NPCCharacter, pos: Vector3) -> void:
	h.global_position = pos
	h.stop_moving()
	h.reset_physics_interpolation()

func _face(h: NPCCharacter, marker: Node3D) -> void:
	h.face_direction(marker.global_basis.z, true)
	h.play(h.anim_idle)

func _stand_point(marker: Node3D) -> Vector3:
	return marker.global_position + marker.global_basis.x * STAND_SIDE - marker.global_basis.z * STAND_BACK

## Animation mới chỉ được áp ở nhịp vật lý sau của nhân vật.
func _wait_applied() -> void:
	for i in 3:
		await get_tree().physics_frame

func _is_off_screen(h: NPCCharacter) -> bool:
	var cam := h.get_viewport().get_camera_3d()
	if cam == null:
		return false
	var tail := h.global_position - h.velocity.normalized() * 2.0
	return not cam.is_position_in_frustum(tail) and not cam.is_position_in_frustum(tail + Vector3.UP * 3.5)

## Chờ người chơi đứng xa từng con vật / người rồi mới cho va chạm lại, để không bị đẩy bật ra.
func _restore_collisions(player: PlayerCharacter) -> void:
	var bodies: Array = [horse, keeper]
	while not bodies.is_empty():
		await get_tree().create_timer(0.25).timeout
		if not is_instance_valid(player):
			return
		for b: NPCCharacter in bodies.duplicate():
			if not is_instance_valid(b) or b.flat_distance(player.global_position) > CLEAR_DISTANCE:
				bodies.erase(b)
				if is_instance_valid(b):
					player.remove_collision_exception_with(b)
