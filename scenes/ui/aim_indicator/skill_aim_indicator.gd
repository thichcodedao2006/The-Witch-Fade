class_name SkillAimIndicator
extends Node3D

## Vùng chỉ báo khi người chơi giữ phím skill, NẰM PHẲNG trên mặt đất như các vùng skill khác:
##  - vòng tầm quanh người dùng (SkillData.target_range > 0);
##  - CIRCLE: hình tròn tại điểm nhắm · LINE: dải chữ nhật theo hướng nhắm · CONE: hình quạt.
## Mesh dựng bằng code đúng kích thước của từng skill (không scale mesh đơn vị) nên viền luôn dày
## edge_width mét dù vùng to hay nhỏ. Có depth test: không vẽ đè lên nhân vật, quái, tường.
## Do SkillCaster (và skill tự nhắm như HOA-07) tạo và điều khiển; không đọc input.

@export var height_offset := 0.06

@export_group("Màu")
@export var fill_color := Color(0.30, 0.62, 1.0, 0.22)
@export var edge_color := Color(0.62, 0.84, 1.0, 0.95)
@export var range_color := Color(0.36, 0.66, 1.0, 0.55)

@export_group("Nét")
## Độ dày viền vùng (m).
@export var edge_width := 0.08
## Độ dày vòng tầm (m).
@export var range_width := 0.06
## Đường chấm của LINE (SkillData.get_dotted_range): khoảng cách giữa hai chấm (m).
@export var dot_gap := 0.45
## Số đoạn của một vòng tròn đầy.
@export var segments := 64

var _shape: SkillData.AreaShape = SkillData.AreaShape.NONE
var _size := Vector2.ZERO
var _range_m := 0.0
var _dotted_m := 0.0
var _range: MeshInstance3D
var _area: MeshInstance3D
var _fill_mat: StandardMaterial3D
var _edge_mat: StandardMaterial3D
var _range_mat: StandardMaterial3D
var _key := ""

func _ready() -> void:
	top_level = true
	for c in get_children():
		c.queue_free()                           # bỏ mesh cũ của scene (torus / cylinder) nếu còn
	_fill_mat = _make_material(fill_color)
	_edge_mat = _make_material(edge_color)
	_range_mat = _make_material(range_color)
	_range = _make_node("Range")
	_area = _make_node("Area")
	hide_indicator()

func show_for(data: SkillData, level: int) -> void:
	_shape = data.area_shape
	_size = data.get_area_size(level)
	_range_m = data.target_range
	_dotted_m = data.get_dotted_range()
	var key := "%d|%s|%s|%s" % [_shape, _size, _range_m, _dotted_m]
	if key != _key:                              # chỉ dựng lại mesh khi đổi skill / cấp
		_key = key
		_range.mesh = _ring_mesh(_range_m) if _range_m > 0.0 else null
		_area.mesh = _area_mesh()
	_range.visible = _range.mesh != null
	_area.visible = _area.mesh != null
	visible = true

func hide_indicator() -> void:
	visible = false

## origin: chân người dùng · dir: hướng nhắm (XZ, đã chuẩn hóa) · target: tâm vùng CIRCLE.
func update_aim(origin: Vector3, dir: Vector3, target: Vector3) -> void:
	var lift := Vector3.UP * height_offset
	if _range.visible:
		_range.global_transform = Transform3D(Basis.IDENTITY, origin + lift)
	if not _area.visible:
		return
	match _shape:
		SkillData.AreaShape.CIRCLE:
			_area.global_transform = Transform3D(Basis.IDENTITY, target + lift)
		SkillData.AreaShape.LINE, SkillData.AreaShape.CONE:
			var d := Vector3(dir.x, 0.0, dir.z)
			if d.length_squared() < 0.0001:
				return
			# Mesh mở theo +Z local; looking_at(-dir) quay +Z về phía dir.
			_area.global_transform = Transform3D(Basis.looking_at(-d.normalized(), Vector3.UP),
				origin + lift)

# =================== Dựng mesh ===================

func _area_mesh() -> ArrayMesh:
	var m := ArrayMesh.new()
	var ew := edge_width
	match _shape:
		SkillData.AreaShape.CIRCLE:
			var r := _size.x
			if r <= 0.0:
				return null
			_add(m, _fan(r, 0.0, TAU, segments), _fill_mat)
			_add(m, _arc(maxf(r - ew, 0.0), r, 0.0, TAU, segments), _edge_mat)
		SkillData.AreaShape.LINE:
			var length := _size.x
			var w := _size.y
			if length <= 0.0 or w <= 0.0:
				return null
			_add(m, _rect(-w * 0.5, w * 0.5, 0.0, length), _fill_mat)
			var edge := PackedVector3Array()
			edge.append_array(_rect(-w * 0.5, -w * 0.5 + ew, 0.0, length))
			edge.append_array(_rect(w * 0.5 - ew, w * 0.5, 0.0, length))
			edge.append_array(_rect(-w * 0.5, w * 0.5, 0.0, ew))
			edge.append_array(_rect(-w * 0.5, w * 0.5, length - ew, length))
			_add(m, edge, _edge_mat)
			if _dotted_m > length:
				_add(m, _dots(length + dot_gap, _dotted_m), _range_mat)
		SkillData.AreaShape.CONE:
			var r := _size.x
			var half := deg_to_rad(_size.y) * 0.5
			if r <= 0.0 or half <= 0.0:
				return null
			var seg := maxi(8, int(segments * half / PI))
			_add(m, _fan(r, -half, half, seg), _fill_mat)
			var edge := _arc(maxf(r - ew, 0.0), r, -half, half, seg)
			edge.append_array(_spoke(-half, r, ew))
			edge.append_array(_spoke(half, r, ew))
			_add(m, edge, _edge_mat)
		_:
			return null
	return m

## Chấm dọc hướng nhắm từ z0, kết thúc bằng một vòng nhỏ tại z1.
func _dots(z0: float, z1: float) -> PackedVector3Array:
	const RING := 0.28
	var v := PackedVector3Array()
	var z := z0
	while z < z1 - RING:
		v.append_array(_rect(-0.04, 0.04, z - 0.06, z + 0.06))
		z += dot_gap
	for p in _arc(RING - range_width, RING, 0.0, TAU, 20):
		v.append(p + Vector3(0.0, 0.0, z1))
	return v

func _ring_mesh(r: float) -> ArrayMesh:
	var m := ArrayMesh.new()
	_add(m, _arc(maxf(r - range_width, 0.0), r, 0.0, TAU, maxi(segments, 96)), _range_mat)
	return m

## Điểm trên mặt đất: góc a đo từ +Z (0 = thẳng hướng nhắm).
static func _p(r: float, a: float) -> Vector3:
	return Vector3(sin(a) * r, 0.0, cos(a) * r)

## Hình quạt đặc bán kính r từ góc a0 tới a1.
static func _fan(r: float, a0: float, a1: float, seg: int) -> PackedVector3Array:
	var v := PackedVector3Array()
	for i in seg:
		var t0 := lerpf(a0, a1, float(i) / seg)
		var t1 := lerpf(a0, a1, float(i + 1) / seg)
		v.append(Vector3.ZERO)
		v.append(_p(r, t0))
		v.append(_p(r, t1))
	return v

## Dải cung giữa hai bán kính (vành tròn / viền cung).
static func _arc(r_in: float, r_out: float, a0: float, a1: float, seg: int) -> PackedVector3Array:
	var v := PackedVector3Array()
	for i in seg:
		var t0 := lerpf(a0, a1, float(i) / seg)
		var t1 := lerpf(a0, a1, float(i + 1) / seg)
		v.append_array(_quad(_p(r_in, t0), _p(r_out, t0), _p(r_out, t1), _p(r_in, t1)))
	return v

## Chữ nhật trên mặt đất: x từ x0 tới x1, z từ z0 tới z1.
static func _rect(x0: float, x1: float, z0: float, z1: float) -> PackedVector3Array:
	return _quad(Vector3(x0, 0.0, z0), Vector3(x1, 0.0, z0), Vector3(x1, 0.0, z1), Vector3(x0, 0.0, z1))

## Cạnh thẳng của hình quạt: dải rộng w từ tâm ra bán kính r theo góc a.
static func _spoke(a: float, r: float, w: float) -> PackedVector3Array:
	var d := _p(1.0, a)
	var n := Vector3(d.z, 0.0, -d.x) * (w * 0.5)
	return _quad(-n, n, d * r + n, d * r - n)

## Hai tam giác của tứ giác abcd. (Mảng Packed truyền theo giá trị nên trả về, không sửa tại chỗ.)
static func _quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> PackedVector3Array:
	return PackedVector3Array([a, b, c, a, c, d])

static func _add(m: ArrayMesh, verts: PackedVector3Array, mat: Material) -> void:
	if verts.is_empty():
		return
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = verts
	var i := m.get_surface_count()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	m.surface_set_material(i, mat)

func _make_node(n: String) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = n
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	return mi

## Phẳng, không đổ bóng, trong suốt, nhìn mặt nào cũng thấy. Có depth test (không đè lên vật).
func _make_material(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.albedo_color = c
	m.render_priority = 1                        # trên các vệt VFX nằm đất (render_priority -1)
	return m
