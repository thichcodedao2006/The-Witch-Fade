class_name StagSeedTrail
extends MeshInstance3D

## Vệt bay của hạt Mộc Hươu (theo MHV.trail trong artifact): dải sáng cộng màu, đầu sáng (light)
## to dần về phía hạt, đuôi màu main mảnh và mờ. Lấy mẫu theo thời gian và làm mượt Catmull-Rom
## nên đường cong vòng cung không bị gãy khúc. Hạt rơi (target bị free) thì đuôi co lại rồi tự hủy.
## Cách dùng: StagSeedTrail.follow(parent, node_hạt, phase, pixel_size).

## Màu theo giai đoạn: [main, light] (PAL của mh_vfx.js).
const COLORS := [
	[Color("#7ED63A"), Color("#C8F560")],
	[Color("#C24BA0"), Color("#E88FD0")],
	[Color("#B34BFF"), Color("#E0B5FF")],
]

## Độ dài vệt tính bằng giây bay (artifact giữ 8 điểm ~ 0,13 s ở 60 fps).
@export var life := 0.16
## Bề rộng ở đầu vệt, tính bằng pixel artifact (artifact: 7 px). Đuôi thu về 1 px.
@export var width_px := 7.0
## Pixel artifact → pixel sprite boss.
@export var px_scale := 1.2
## Số đoạn chia nhỏ giữa 2 mẫu khi làm mượt.
@export var subdiv := 4

var target: Node3D
var _main := Color.WHITE
var _light := Color.WHITE
var _px := 0.0234375
var _pts: Array[Vector3] = []
var _times: Array[float] = []
var _clock := 0.0
var _imesh := ImmediateMesh.new()

static func follow(parent: Node, node: Node3D, phase: int, pixel_size: float) -> StagSeedTrail:
	if parent == null or node == null:
		return null
	var t := StagSeedTrail.new()
	t.target = node
	var cs: Array = COLORS[clampi(phase, 0, COLORS.size() - 1)]
	t._main = cs[0]
	t._light = cs[1]
	t._px = pixel_size
	# Hạt / đạn pooled về kho thì rời cây (không bị free): thôi bám ngay, kẻo bám theo lượt dùng lại sau.
	node.tree_exiting.connect(t._on_target_exiting, CONNECT_ONE_SHOT)
	parent.add_child(t)
	return t

func _on_target_exiting() -> void:
	target = null

func _ready() -> void:
	top_level = true
	global_transform = Transform3D.IDENTITY
	mesh = _imesh
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD     # như "lighter" của artifact
	mat.vertex_color_use_as_albedo = true
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.no_depth_test = true
	material_override = mat

func _physics_process(delta: float) -> void:
	_clock += delta
	if is_instance_valid(target) and target.is_inside_tree():
		_pts.push_front(target.global_position)
		_times.push_front(_clock)
	while _times.size() > 0 and _clock - _times.back() > life:
		_pts.pop_back()
		_times.pop_back()
	if _pts.size() < 2:
		_imesh.clear_surfaces()
		if target == null or not is_instance_valid(target):
			queue_free()
		return
	_draw()

## Catmull-Rom qua các mẫu (đầu → đuôi), trả các điểm đã làm mượt kèm tuổi 0..1 (0 = đầu).
func _smooth() -> Array:
	var out: Array = []
	var n := _pts.size()
	for i in n - 1:
		var p0 := _pts[maxi(i - 1, 0)]
		var p1 := _pts[i]
		var p2 := _pts[i + 1]
		var p3 := _pts[mini(i + 2, n - 1)]
		var a1 := (_clock - _times[i]) / life
		var a2 := (_clock - _times[i + 1]) / life
		for s in subdiv:
			var t := float(s) / subdiv
			var p := 0.5 * ((2.0 * p1) + (-p0 + p2) * t + (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * t * t \
				+ (-p0 + 3.0 * p1 - 3.0 * p2 + p3) * t * t * t)
			out.append([p, lerpf(a1, a2, t)])
	out.append([_pts[n - 1], (_clock - _times[n - 1]) / life])
	return out

func _draw() -> void:
	_imesh.clear_surfaces()
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var pts := _smooth()
	var n := pts.size()
	if n < 2:
		return
	var w_head := width_px * px_scale * _px
	var w_tail := 1.0 * px_scale * _px
	_imesh.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for i in n:
		var p: Vector3 = pts[i][0]
		var u := 1.0 - clampf(pts[i][1], 0.0, 1.0)          # 1 = đầu (sát hạt), 0 = đuôi
		var along: Vector3 = (pts[maxi(i - 1, 0)][0] - pts[mini(i + 1, n - 1)][0])
		if along.length() < 0.0001:
			along = Vector3.UP
		var side := along.normalized().cross((cam.global_position - p).normalized()).normalized()
		var hw := lerpf(w_tail, w_head, u) * 0.5
		# artifact: phần gần hạt (u > 0,6) màu light, còn lại main; alpha = u × 0,8.
		var c := _main.lerp(_light, smoothstep(0.45, 0.75, u))
		c.a = u * 0.8
		_imesh.surface_set_color(c)
		_imesh.surface_add_vertex(p + side * hw)
		_imesh.surface_set_color(c)
		_imesh.surface_add_vertex(p - side * hw)
	_imesh.surface_end()
