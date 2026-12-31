class_name StagTether
extends MeshInstance3D

## Dây hút sinh lực của Mộc Hươu (drain() trong artifact): đường lượn sóng từ điểm a (miệng boss) tới
## điểm b (ngực người chơi), sóng sin(u·12 − t·14)·6 px, mạnh nhất ở giữa dây. Chưa hút (active = false):
## mảnh 1 px màu mid, mờ 0,5. Đang hút: dày 3 px màu main + 6 hạt sáng (core) chạy từ người chơi về boss.
## Vẽ bằng ImmediateMesh, dải luôn quay về camera, không bị che (lớp 'f' của artifact).
## Cách dùng: StagTether.make(parent, phase, pixel_size), mỗi frame set_points(a, b).

## Màu theo giai đoạn [mid, main, core] (PAL của index.html).
const COLORS := [
	[Color("#D4F55C"), Color("#7ED63A"), Color("#FFF7A8")],
	[Color("#C24BA0"), Color("#7ED63A"), Color("#F4FFE0")],
	[Color("#B34BFF"), Color("#B34BFF"), Color("#E0B5FF")],
]

@export var px_scale := 1.2
@export var segments := 20
@export var wave_px := 6.0

var a := Vector3.ZERO
var b := Vector3.ZERO
var active := false
var _cols: Array = COLORS[1]
var _px := 0.0234375
var _t := 0.0
var _imesh := ImmediateMesh.new()

static func make(parent: Node, phase: int, pixel_size: float) -> StagTether:
	var t := StagTether.new()
	t._cols = COLORS[clampi(phase, 0, COLORS.size() - 1)]
	t._px = pixel_size
	parent.add_child(t)
	return t

func _ready() -> void:
	top_level = true
	global_transform = Transform3D.IDENTITY
	mesh = _imesh
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat := MaterialBank.shared(&"stag_tether", func() -> StandardMaterial3D:
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.vertex_color_use_as_albedo = true
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		m.no_depth_test = true
		m.render_priority = 1
		return m)
	material_override = mat

## Đổi màu [mid, main, core].
func set_colors(cols: Array) -> void:
	_cols = cols

func set_points(from: Vector3, to: Vector3) -> void:
	a = from
	b = to

func _process(delta: float) -> void:
	_t += delta
	_imesh.clear_surfaces()
	var cam := get_viewport().get_camera_3d()
	if cam == null or a.distance_to(b) < 0.01:
		return
	var up := cam.global_basis.y.normalized()
	var unit := px_scale * _px
	var col: Color = _cols[1] if active else _cols[0]
	col.a = 0.95 if active else 0.5
	var w := (3.0 if active else 1.0) * unit
	_imesh.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for i in segments + 1:
		var u := float(i) / segments
		var p := _point(u, up, unit)
		var along := _point(minf(u + 0.02, 1.0), up, unit) - _point(maxf(u - 0.02, 0.0), up, unit)
		var side := along.normalized().cross((cam.global_position - p).normalized()).normalized()
		_imesh.surface_set_color(col)
		_imesh.surface_add_vertex(p + side * w * 0.5)
		_imesh.surface_set_color(col)
		_imesh.surface_add_vertex(p - side * w * 0.5)
	_imesh.surface_end()
	if not active:
		return
	# 6 hạt 3×3 px chạy từ người chơi (u = 1) về boss (u = 0), trên đường thẳng như artifact.
	var right := cam.global_basis.x.normalized()
	var h := 1.5 * unit
	var core: Color = _cols[2]
	_imesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 6:
		var u := 1.0 - fmod(_t * 1.5 + i / 6.0, 1.0)
		var c := a.lerp(b, u)
		var q := [c - right * h - up * h, c + right * h - up * h, c + right * h + up * h, c - right * h + up * h]
		for k in [0, 1, 2, 0, 2, 3]:
			_imesh.surface_set_color(core)
			_imesh.surface_add_vertex(q[k])
	_imesh.surface_end()

func _point(u: float, up: Vector3, unit: float) -> Vector3:
	return a.lerp(b, u) + up * sin(u * 12.0 - _t * 14.0) * wave_px * unit * sin(u * PI)
