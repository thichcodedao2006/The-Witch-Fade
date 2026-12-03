# res://scripts/npc/land/land_npc.gd
class_name LandNPC
extends NPCCharacter

## NPC đi trên đất: có trọng lực, né vật cản bằng tia dò theo nhiều hướng.
## Hướng thẳng tới đích bị chặn → thử lệch dần sang hai bên, chọn hướng thông đầu tiên.
## Tắt avoid_obstacles để dùng hành vi cũ (gặp vật cản thì dừng, dựa vào RayCast trong Direction).
##
##   Direction
##   ├── FrontRayCast3D   (chỉ dùng khi avoid_obstacles = false)
##   └── DownRayCast3D    (chỉ dùng khi avoid_obstacles = false)

@export_group("Né vật cản")
@export var avoid_obstacles := true
## Độ dài tia dò phía trước (mét).
@export var probe_length := 1.2
## Độ cao bắn tia so với gốc NPC (ngang thân, cao hơn mặt đất).
@export var probe_height := 0.6
## Các góc lệch thử lần lượt khi đường thẳng bị chặn (độ), thử cả hai bên.
@export var probe_angles: PackedFloat32Array = [30.0, 60.0, 90.0, 120.0]
## Lớp mà tia dò coi là vật cản (layer 1 = world: tường, hàng rào…).
@export_flags_3d_physics var probe_mask := 1
## Kiểm tra mép vực (phía trước phải còn đất). Cần mặt đất nằm trong probe_mask.
@export var check_ledge := false
## Giữ hướng vòng tránh bao lâu trước khi thử lại đường thẳng (giây).
@export var detour_hold := 0.4

var front_ray_cast: RayCast3D
var down_ray_cast: RayCast3D

var _detour_dir := Vector3.ZERO
var _detour_left := 0.0
var _side := 1.0            # bên ưu tiên khi vòng (1 = trái, -1 = phải), nhớ lần trước để không lắc
var _all_blocked := false

func _ready() -> void:
	gravity_enabled = true
	front_ray_cast = get_node_or_null("Direction/FrontRayCast3D")
	down_ray_cast = get_node_or_null("Direction/DownRayCast3D")
	super._ready()

func _physics_process(delta: float) -> void:
	if _detour_left > 0.0:
		_detour_left -= delta
	super._physics_process(delta)

## State hỏi: còn đường đi không. Khi né vật cản: chỉ "bị chặn" khi mọi hướng thử đều tắc.
func is_path_blocked() -> bool:
	if avoid_obstacles:
		return _all_blocked
	return _legacy_blocked()

func move_to_point(point: Vector3, speed: float, arrive_distance := 0.3) -> bool:
	if not avoid_obstacles:
		var arrived := super.move_to_point(point, speed, arrive_distance)
		if not arrived and _legacy_blocked():
			stop_moving()
		return arrived

	var to := point - global_position
	to.y = 0.0
	if to.length() <= arrive_distance:
		stop_moving()
		_all_blocked = false
		_detour_left = 0.0
		return true

	var dir := _steer(to.normalized())
	_all_blocked = dir == Vector3.ZERO
	if _all_blocked:
		stop_moving()
		return false
	velocity.x = dir.x * speed
	velocity.z = dir.z * speed
	face_direction(dir)
	return false

# =================== Dò đường ===================

func _steer(want: Vector3) -> Vector3:
	# Đang vòng tránh: giữ hướng cũ một lúc cho khỏi giật, trừ khi hướng đó cũng tắc.
	if _detour_left > 0.0 and _is_clear(_detour_dir):
		return _detour_dir
	if _is_clear(want):
		_detour_left = 0.0
		return want
	for a in probe_angles:
		for s in [_side, -_side]:
			var d := want.rotated(Vector3.UP, deg_to_rad(a) * s)
			if _is_clear(d):
				_side = s
				_detour_dir = d
				_detour_left = detour_hold
				return d
	return Vector3.ZERO

func _is_clear(dir: Vector3) -> bool:
	var space := get_world_3d().direct_space_state
	var from := global_position + Vector3.UP * probe_height
	var q := PhysicsRayQueryParameters3D.create(from, from + dir * probe_length, probe_mask, [get_rid()])
	if not space.intersect_ray(q).is_empty():
		return false
	if check_ledge:
		var tip := from + dir * probe_length * 0.6
		var dq := PhysicsRayQueryParameters3D.create(
			tip, tip + Vector3.DOWN * (probe_height + 1.5), probe_mask, [get_rid()])
		if space.intersect_ray(dq).is_empty():
			return false
	return true

func _legacy_blocked() -> bool:
	if is_on_wall():
		return true
	if front_ray_cast and front_ray_cast.enabled and front_ray_cast.is_colliding():
		return true
	return down_ray_cast != null and down_ray_cast.enabled and not down_ray_cast.is_colliding()
