# res://scenes/skills/player/moc/instances/root_ground_mark.gd
class_name RootGroundMark
extends MeshInstance3D

## Nét vẽ nằm phẳng trên mặt đất của Rễ Trói: vết nứt gấp khúc, vòng chấm, mảng đất sẫm.
## Cách dùng: add_child → đặt vị trí → add_crack / add_ring / add_disc → commit() → chỉnh grow, glow, fade.
## Mọi toạ độ truyền vào là cục bộ (so với gốc node).

const SHADER := preload("res://assets/shaders/world/root_ground_mark.gdshader")

## Cao hơn mặt đất chừng này mét để không nhấp nháy với sàn.
const LIFT := 0.04

var grow := 1.0:
	set(v):
		grow = v
		_mat.set_shader_parameter(&"grow", v)
var glow := 1.0:
	set(v):
		glow = v
		_mat.set_shader_parameter(&"glow", v)
var fade := 1.0:
	set(v):
		fade = v
		_mat.set_shader_parameter(&"fade", v)
var ahead := 0.0:
	set(v):
		ahead = v
		_mat.set_shader_parameter(&"ahead", v)

var _mat := ShaderMaterial.new()
var _verts := PackedVector3Array()
var _uvs := PackedVector2Array()
var _colors := PackedColorArray()


func _init() -> void:
	_mat.shader = SHADER
	material_override = _mat
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## Đường nứt gấp khúc từ a tới b, bám theo mặt đất.
func add_crack(a: Vector3, b: Vector3, width := 0.1, jitter := 0.12) -> void:
	var flat := Vector3(b.x - a.x, 0.0, b.z - a.z)
	var length := flat.length()
	if length < 0.05:
		return
	var side := flat.normalized().cross(Vector3.UP)
	var n := maxi(3, ceili(length / 0.3))
	var pts := PackedVector3Array()
	for i in n + 1:
		var p := a.lerp(b, float(i) / n)
		if i > 0 and i < n:
			p += side * randf_range(-jitter, jitter)
		pts.append(_to_ground(p))
	_add_line(pts, width, 0.0, 0.0)
	_add_line(pts, width * 0.45, 1.0, 0.005)       # lõi nằm trên viền một chút


## Vòng tròn gồm dashes nét ngắn, vẽ dần theo grow.
func add_ring(radius: float, dashes := 72, width := 0.07) -> void:
	for i in dashes:
		var u := (i + 0.5) / dashes
		var a0 := TAU * (i + 0.2) / dashes
		var a1 := TAU * (i + 0.8) / dashes
		var p0 := _to_ground(Vector3(cos(a0), 0.0, sin(a0)) * radius)
		var p1 := _to_ground(Vector3(cos(a1), 0.0, sin(a1)) * radius)
		_add_quad(p0, p1, width, u, u, Color(1, 0, 0, 1))


## Mảng đất sẫm (core = 0) hoặc lớp phủ xanh nhạt (core = 1).
func add_disc(radius: float, alpha: float, core := 0.0) -> void:
	var c := Color(core, 0, 0, alpha)
	for i in 24:
		var a0 := TAU * i / 24.0
		var a1 := TAU * (i + 1) / 24.0
		for p: Vector3 in [Vector3.ZERO, Vector3(cos(a0), 0, sin(a0)) * radius, Vector3(cos(a1), 0, sin(a1)) * radius]:
			_verts.append(_to_ground(p) - Vector3.UP * 0.01)
			_uvs.append(Vector2.ZERO)
			_colors.append(c)


## Dựng mesh từ các nét đã thêm.
func commit() -> void:
	if _verts.is_empty():
		return
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = _verts
	arr[Mesh.ARRAY_TEX_UV] = _uvs
	arr[Mesh.ARRAY_COLOR] = _colors
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	mesh = m


func fade_out(seconds: float) -> void:
	var tw := create_tween()
	tw.tween_property(self, ^"fade", 0.0, seconds)
	tw.tween_callback(queue_free)


func _add_line(pts: PackedVector3Array, width: float, core: float, lift: float) -> void:
	var up := Vector3.UP * lift
	var n := pts.size() - 1
	for i in n:
		_add_quad(pts[i] + up, pts[i + 1] + up, width, float(i) / n, float(i + 1) / n, Color(core, 0, 0, 1))


func _add_quad(p0: Vector3, p1: Vector3, width: float, u0: float, u1: float, c: Color) -> void:
	var side := Vector3(p1.x - p0.x, 0.0, p1.z - p0.z).normalized().cross(Vector3.UP) * width * 0.5
	for v: Array in [[p0 - side, u0], [p0 + side, u0], [p1 + side, u1], [p0 - side, u0], [p1 + side, u1], [p1 - side, u1]]:
		_verts.append(v[0])
		_uvs.append(Vector2(v[1], 0.0))
		_colors.append(c)


## Hạ điểm cục bộ xuống mặt đất bên dưới (dốc, bậc thấp).
func _to_ground(p: Vector3) -> Vector3:
	var g := Ground.snap(self, global_position + p, Ground.WORLD_MASK, 0.6, 1.5)
	return g - global_position + Vector3.UP * LIFT
