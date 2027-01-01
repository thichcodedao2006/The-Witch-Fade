class_name StagSporeSpray
extends MeshInstance3D

## Đám bào tử phun từ miệng Mộc Hươu vào vùng hình quạt (theo f() của sporeCone() trong artifact):
## 90 hạt vuông 2–3 px, mỗi hạt bay vòng cung từ miệng tới một điểm trong quạt (nâng lên 20–34 px),
## xuất phát lệch nhau theo i % 9, mờ dần trong life giây. Vẽ đè lên trên như lớp 'f' của artifact.
## Cách dùng: StagSporeSpray.spray(parent, miệng, gốc_quạt, hướng, dài, nửa_góc, màu_bào_tử, màu_tím, pixel_size).

const COUNT := 90

@export var life := 1.2
## Pixel artifact → pixel sprite boss.
@export var px_scale := 1.2

var mouth := Vector3.ZERO
var _targets: PackedVector3Array = []
var _px := 0.0234375
var _c_spore := Color("#E8F5A0")
var _c_hex := Color("#C9A0FF")
var _t := 0.0
var _imesh := ImmediateMesh.new()

static func spray(parent: Node, from: Vector3, origin: Vector3, dir: Vector3, length: float,
		half_angle: float, spore: Color, hex: Color, pixel_size: float) -> StagSporeSpray:
	var s := StagSporeSpray.new()
	s.mouth = from
	s._px = pixel_size
	s._c_spore = spore
	s._c_hex = hex
	var unit := pixel_size * s.px_scale
	var d := Vector3(dir.x, 0.0, dir.z).normalized()
	for i in COUNT:
		var v := -half_angle + 2.0 * half_angle * fmod(i * 0.618, 1.0)
		var r := length * (fmod(i * 0.37, 1.0) + 0.08)
		var p := origin + d.rotated(Vector3.UP, v) * r
		s._targets.append(p + Vector3.UP * (20.0 + i % 15) * unit)
	parent.add_child(s)
	return s

func _ready() -> void:
	top_level = true
	global_transform = Transform3D.IDENTITY
	mesh = _imesh
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat := MaterialBank.shared(&"stag_spore_spray", func() -> StandardMaterial3D:
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.vertex_color_use_as_albedo = true
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		m.no_depth_test = true
		m.render_priority = 1
		return m)
	material_override = mat

func _process(delta: float) -> void:
	_t += delta
	if _t >= life:
		queue_free()
		return
	_draw()

func _draw() -> void:
	_imesh.clear_surfaces()
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var k := _t / life
	var unit := _px * px_scale
	var right := cam.global_basis.x.normalized()
	var up := cam.global_basis.y.normalized()
	var al := minf(1.0, (1.0 - k) * 1.4)
	var any := false
	for i in COUNT:
		var u := minf(1.0, k * 2.2 - (i % 9) * 0.05)
		if u <= 0.0:
			continue
		if not any:
			_imesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
			any = true
		var p := mouth + (_targets[i] - mouth) * u + up * sin(PI * u) * 20.0 * unit
		var c: Color = _c_spore if i % 3 != 0 else _c_hex
		c.a = al
		var hs := (1.0 if i % 4 != 0 else 1.5) * unit      # 2 px / 3 px
		var a := p - right * hs - up * hs
		var b := p + right * hs - up * hs
		var cc := p + right * hs + up * hs
		var dd := p - right * hs + up * hs
		for v in [a, b, cc, a, cc, dd]:
			_imesh.surface_set_color(c)
			_imesh.surface_add_vertex(v)
	if any:
		_imesh.surface_end()
