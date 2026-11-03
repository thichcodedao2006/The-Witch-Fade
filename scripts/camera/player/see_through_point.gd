class_name SeeThroughTarget
extends Node3D

## Mỗi frame: kiểm tra con cáo có bị vật cản che không (bắn tia từ camera tới vài điểm trên người),
## rồi báo cho shader của vật cản vị trí, khoảng cách và độ mạnh của lỗ khoét.
## Đặt node này ngang ngực nhân vật.

## Điểm chân (thường là node gốc Player). Trống: dùng node cha.
@export var feet: Node3D
## Layer của vật cản có thể che con cáo (cây, đá, tường…).
@export_flags_3d_physics var occluder_mask := 1
## Các điểm kiểm tra bị che, tính so với node này (mét): ngực, đầu, chân.
@export var probe_offsets: Array[Vector3] = [Vector3.ZERO, Vector3(0, 0.5, 0), Vector3(0, -0.5, 0)]
## Thời gian lỗ mở ra / khép lại (giây).
@export var fade_time := 0.15

## true: chỉ khoét khi người chơi ở trong một SeeThroughZone. false: khoét ở mọi nơi.
@export var require_zone := true

var _zones: Array[SeeThroughZone] = []
var _strength := 0.0

func _process(delta: float) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return

	var target := 1.0 if in_zone() and _is_occluded(cam) else 0.0
	_strength = move_toward(_strength, target, delta / maxf(fade_time, 0.001))

	var screen := cam.unproject_position(global_position)
	var size := get_viewport().get_visible_rect().size
	var view_pos := cam.global_transform.affine_inverse() * global_position
	var feet_node := feet if feet else get_parent() as Node3D

	RenderingServer.global_shader_parameter_set(&"player_screen_uv", screen / size)
	RenderingServer.global_shader_parameter_set(&"player_view_dist", -view_pos.z)
	RenderingServer.global_shader_parameter_set(&"player_feet_y", feet_node.global_position.y)
	RenderingServer.global_shader_parameter_set(&"see_through_strength", _strength)

## Có vật cản nào nằm giữa camera và một trong các điểm kiểm tra không.
func _is_occluded(cam: Camera3D) -> bool:
	var space := get_world_3d().direct_space_state
	var from := cam.global_position
	var exclude: Array[RID] = []
	var body := get_parent() as CollisionObject3D
	if body:
		exclude.append(body.get_rid())
	for offset in probe_offsets:
		var to := global_position + offset
		var query := PhysicsRayQueryParameters3D.create(from, to, occluder_mask, exclude)
		query.collide_with_areas = false
		if not space.intersect_ray(query).is_empty():
			return true
	return false
	
func add_zone(zone: SeeThroughZone) -> void:
	if not _zones.has(zone):
		_zones.append(zone)

func remove_zone(zone: SeeThroughZone) -> void:
	_zones.erase(zone)

func in_zone() -> bool:
	return not require_zone or not _zones.is_empty()
