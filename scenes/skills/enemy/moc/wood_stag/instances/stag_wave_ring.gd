class_name StagWaveRing
extends MeshInstance3D

## Vòng sóng năng lượng nằm phẳng trên đất, lan từ tâm ra (coreRing() của artifact): 3 dải đồng tâm
## [dark 9 px · 0,35], [mid 5 px · 0,8], [core 2 px · 1], mờ dần theo bán kính (1 − r/max_r·0,6).
## Bán kính tăng speed m/s tới max_r rồi tự hủy. Bề rộng dải tính theo px artifact (60 px = 1 m artifact).
## Cách dùng: StagWaveRing.spawn(parent, center, phase, speed, max_r, m_per_artifact_m).

## Màu theo giai đoạn [dark, mid, core] (PAL của index.html).
const COLORS := [
	[Color("#1F7A4D"), Color("#D4F55C"), Color("#FFF7A8")],
	[Color("#6E2A5A"), Color("#C24BA0"), Color("#F4FFE0")],
	[Color("#7819B8"), Color("#B34BFF"), Color("#E0B5FF")],
]
const BANDS := [[9.0, 0, 0.35], [5.0, 1, 0.8], [2.0, 2, 1.0]]

@export var segments := 96
@export var height := 0.04

var center := Vector3.ZERO
var speed := 6.0
var max_r := 8.0
var radius := 0.0
var _m := 1.0
var _cols: Array = COLORS[1]
var _imesh := ImmediateMesh.new()

static func spawn(parent: Node, at: Vector3, phase: int, spd: float, max_radius: float, m_scale: float) -> StagWaveRing:
	var w := StagWaveRing.new()
	w.center = at
	w.speed = spd
	w.max_r = max_radius
	w._m = m_scale
	w._cols = COLORS[clampi(phase, 0, COLORS.size() - 1)]
	parent.add_child(w)
	return w

func _ready() -> void:
	top_level = true
	global_transform = Transform3D.IDENTITY
	mesh = _imesh
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat := MaterialBank.shared(&"stag_wave_ring", func() -> StandardMaterial3D:
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.vertex_color_use_as_albedo = true
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		return m)
	material_override = mat

func _process(delta: float) -> void:
	radius += speed * delta
	if radius > max_r:
		queue_free()
		return
	_imesh.clear_surfaces()
	var fade := 1.0 - radius / max_r * 0.6
	var r_world := radius * _m
	for band in BANDS:
		var hw: float = band[0] / 60.0 * _m * 0.5
		var c: Color = _cols[band[1]]
		c.a = band[2] * fade
		var r0 := maxf(r_world - hw, 0.0)
		var r1 := r_world + hw
		_imesh.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
		for i in segments + 1:
			var a := TAU * i / segments
			var d := Vector3(cos(a), 0.0, sin(a))
			_imesh.surface_set_color(c)
			_imesh.surface_add_vertex(center + d * r1 + Vector3.UP * height)
			_imesh.surface_set_color(c)
			_imesh.surface_add_vertex(center + d * r0 + Vector3.UP * height)
		_imesh.surface_end()
