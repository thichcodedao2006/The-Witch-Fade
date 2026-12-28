class_name FireWave
extends MeshInstance3D

## Sóng lửa quét ra từ tâm nổ của Viêm Đế (HOA-07). Chỉ là hình ảnh, không gây đòn.
## Hai mặt trong một lưới: vành lửa nằm trên đất và các ngọn lửa đứng cưỡi trên vành.
## Lưới dùng chung, dựng một lần; mỗi frame chỉ đổi vài tham số shader.
## Đặt node không xoay, không phóng to (shader tính theo trục thế giới).

const SEGMENTS := 64
const FLAMES := 30

@export var ring_material: ShaderMaterial
@export var flame_material: ShaderMaterial
@export var start_radius := 1.5
@export var end_radius := 17.7
@export var duration := 0.85

static var _shared_mesh: ArrayMesh

func _ready() -> void:
	if _shared_mesh == null:
		_shared_mesh = _build_mesh()
	mesh = _shared_mesh
	set_surface_override_material(0, ring_material)
	set_surface_override_material(1, flame_material)
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Shader đẩy đỉnh ra xa hơn lưới gốc: khai vùng thật để không bị cắt mất.
	var r := end_radius + 2.0
	custom_aabb = AABB(Vector3(-r, -1.0, -r), Vector3(r * 2.0, 5.0, r * 2.0))
	_set_progress(0.0)

## Quét ra rồi tự xóa.
func play() -> void:
	var tw := create_tween()
	tw.tween_method(_set_progress, 0.0, 1.0, duration)
	tw.tween_callback(queue_free)

func _set_progress(k: float) -> void:
	var r := lerpf(start_radius, end_radius, 1.0 - pow(1.0 - k, 3.0))
	ring_material.set_shader_parameter(&"radius", r)
	ring_material.set_shader_parameter(&"progress", k)
	flame_material.set_shader_parameter(&"radius", r * 0.97)

static func _build_mesh() -> ArrayMesh:
	var out := ArrayMesh.new()
	var ring := SurfaceTool.new()
	ring.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in SEGMENTS + 1:
		var a := TAU * i / SEGMENTS
		for side in 2:
			ring.set_uv(Vector2(float(i) / SEGMENTS, side))
			ring.add_vertex(Vector3(cos(a), 0.0, sin(a)))
	for i in SEGMENTS:
		var v := i * 2
		for k: int in [v, v + 1, v + 2, v + 1, v + 3, v + 2]:
			ring.add_index(k)
	ring.commit(out)

	var flames := SurfaceTool.new()
	flames.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in FLAMES:
		var a := TAU * i / FLAMES
		for corner: Vector2 in [Vector2(-0.5, 0.0), Vector2(0.5, 0.0), Vector2(0.5, 1.0), Vector2(-0.5, 1.0)]:
			flames.set_uv(Vector2(i, 0.0))
			flames.set_uv2(corner)
			flames.add_vertex(Vector3(cos(a), 0.0, sin(a)))
		for k: int in [0, 1, 2, 0, 2, 3]:
			flames.add_index(i * 4 + k)
	flames.commit(out)
	return out
