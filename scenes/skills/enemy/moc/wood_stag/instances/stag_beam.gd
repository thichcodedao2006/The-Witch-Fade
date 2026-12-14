class_name StagBeam
extends MeshInstance3D

## Tia Thái Dương của Mộc Hươu và vạch báo của nó, vẽ bằng shader theo MHV.beam (mh_vfx.js)
## thay cho sprite sheet BEAM kéo giãn. Hình là một dải quay về camera nối điểm a → b,
## luôn vẽ đè lên trên (như lớp 'f' của artifact).
## Cách dùng: StagBeam.beam(parent, phase, pixel_size) hoặc StagBeam.tele(parent, màu, pixel_size),
## rồi gọi set_points(a, b) mỗi khi điểm đổi.

const SHADER := preload("res://scenes/skills/enemy/moc/wood_stag/instances/stag_beam.gdshader")

## PAL của mh_vfx.js theo giai đoạn: [mid, main, light, core, white].
const PALETTE := [
	[Color("#3FA83A"), Color("#7ED63A"), Color("#C8F560"), Color("#FFF7A8"), Color("#FBFFEC")],
	[Color("#6E2A5A"), Color("#C24BA0"), Color("#E88FD0"), Color("#FFF4FB"), Color("#FFFFFF")],
	[Color("#7819B8"), Color("#B34BFF"), Color("#E0B5FF"), Color("#FFFFFF"), Color("#FFFFFF")],
]

## Pixel artifact → pixel sprite boss.
@export var px_scale := 1.2
## Bề rộng tia theo mét đấu trường artifact (o.w). Bề rộng vẽ = max(10, w·60·(.6+.4|sin góc|)·.42) px.
@export var w_m := 1.2
## Độ dày vạch báo (px artifact).
@export var line_px := 2.0

var a := Vector3.ZERO
var b := Vector3.ZERO
var _mode := 1
var _px := 0.0234375
var _t := 0.0
var _mat := ShaderMaterial.new()
var _imesh := ImmediateMesh.new()

static func beam(parent: Node, phase: int, pixel_size: float) -> StagBeam:
	var s := StagBeam.new()
	s._mode = 1
	s._px = pixel_size
	var cs: Array = PALETTE[clampi(phase, 0, PALETTE.size() - 1)]
	for i in 5:
		s._mat.set_shader_parameter([&"c_mid", &"c_main", &"c_light", &"c_core", &"c_white"][i], cs[i])
	parent.add_child(s)
	return s

static func tele(parent: Node, color: Color, pixel_size: float) -> StagBeam:
	var s := StagBeam.new()
	s._mode = 0
	s._px = pixel_size
	s._mat.set_shader_parameter(&"c_mid", color)
	parent.add_child(s)
	return s

func _ready() -> void:
	top_level = true
	global_transform = Transform3D.IDENTITY
	mesh = _imesh
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_mat.shader = SHADER
	_mat.render_priority = 2
	_mat.set_shader_parameter(&"beam_mode", _mode)
	_mat.set_shader_parameter(&"line_w", line_px)
	material_override = _mat

func set_points(from: Vector3, to: Vector3) -> void:
	a = from
	b = to
	_rebuild()

func set_alpha(v: float) -> void:
	_mat.set_shader_parameter(&"alpha", clampf(v, 0.0, 1.0))

func _process(delta: float) -> void:
	_t += delta
	_mat.set_shader_parameter(&"t", _t)
	_rebuild()       # camera có thể di chuyển

func _rebuild() -> void:
	_imesh.clear_surfaces()
	var cam := get_viewport().get_camera_3d() if is_inside_tree() else null
	if cam == null:
		return
	var d := b - a
	var dist := d.length()
	if dist < 0.01:
		return
	var unit := _px * px_scale                     # mét / pixel artifact
	var x := d / dist
	var side := cam.global_basis.z.cross(x).normalized()
	if side.length() < 0.5:
		side = cam.global_basis.y
	# bề rộng theo góc trên màn hình như artifact (tia chạy dọc màn hình thì dày hơn)
	var sa := cam.unproject_position(a)
	var sb := cam.unproject_position(b)
	var ang := atan2(sb.y - sa.y, sb.x - sa.x)
	var w_px := maxf(10.0, w_m * 60.0 * (0.6 + 0.4 * absf(sin(ang))) * 0.42)
	var L := dist / unit
	var m := 0.0 if _mode == 0 else w_px * 2.6
	var h := line_px if _mode == 0 else w_px * 2.6
	_mat.set_shader_parameter(&"L", L)
	_mat.set_shader_parameter(&"W", w_px)
	var corners := [Vector2(-m, -h), Vector2(L + m, -h), Vector2(-m, h), Vector2(L + m, h)]
	_imesh.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for c: Vector2 in corners:
		_imesh.surface_set_uv(c)
		_imesh.surface_add_vertex(a + x * c.x * unit + side * c.y * unit)
	_imesh.surface_end()
