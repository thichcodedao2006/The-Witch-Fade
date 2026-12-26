# res://scenes/skills/player/moc/instances/heal_aura.gd
class_name HealAura
extends MeshInstance3D

## Hào quang xanh quanh Bãi Gai, báo chỗ này hồi máu: màn sáng thấp ở mép bãi + quầng dưới đất.
## Cả hai nằm trong một mesh, vẽ bằng shader nên không tốn ảnh nào.
## Cách dùng: build(bán kính) → show_aura() → set_occupied() khi có người đứng trong → hide_aura().

const SHADER := preload("res://assets/shaders/world/heal_aura.gdshader")
const SEGMENTS := 48

@export var wall_height := 0.9
## Độ sáng khi bãi trống / khi có người đang được hồi máu.
@export var idle_power := 0.55
@export var occupied_power := 0.95
## Bề rộng quầng đất ra ngoài và vào trong mép bãi (mét).
@export var glow_out := 0.58
@export var glow_in := 0.46

var _mat := ShaderMaterial.new()
var _tween: Tween
var _shown := false
var _occupied := false


func _init() -> void:
	_mat.shader = SHADER
	_mat.set_shader_parameter(&"power", 0.0)
	material_override = _mat
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func build(radius: float) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var wall_r := radius + 0.06
	for i in SEGMENTS:
		var u0 := float(i) / SEGMENTS
		var u1 := float(i + 1) / SEGMENTS
		_ring(st, u0, u1, radius, radius + glow_out, 0.0, 0.0, Color(0, 0, 0))
		_ring(st, u0, u1, radius, radius - glow_in, 0.0, 0.0, Color(0, 0, 0))
		_ring(st, u0, u1, radius + 0.03, radius + 0.065, 0.01, 0.01, Color(0, 1, 0))
		_ring(st, u0, u1, wall_r, wall_r, 0.0, wall_height, Color(1, 0, 0))
	mesh = st.commit()
	visible = false


func show_aura(seconds := 0.5) -> void:
	_shown = true
	visible = true
	_fade(seconds)


func hide_aura(seconds := 0.25) -> void:
	_shown = false
	_fade(seconds)


func set_occupied(on: bool) -> void:
	if on == _occupied:
		return
	_occupied = on
	if _shown:
		_fade(0.4)


func _fade(seconds: float) -> void:
	var to := (occupied_power if _occupied else idle_power) if _shown else 0.0
	if _tween and _tween.is_valid():
		_tween.kill()
	_tween = create_tween()
	_tween.tween_property(_mat, ^"shader_parameter/power", to, seconds)
	if not _shown:
		_tween.tween_callback(hide)


## Một ô của vành: từ bán kính r0 (cao y0, UV.y = 0) tới r1 (cao y1, UV.y = 1).
func _ring(st: SurfaceTool, u0: float, u1: float, r0: float, r1: float, y0: float, y1: float, c: Color) -> void:
	var d0 := Vector3(cos(TAU * u0), 0.0, sin(TAU * u0))
	var d1 := Vector3(cos(TAU * u1), 0.0, sin(TAU * u1))
	var a := d0 * r0 + Vector3.UP * y0
	var b := d1 * r0 + Vector3.UP * y0
	var e := d1 * r1 + Vector3.UP * y1
	var f := d0 * r1 + Vector3.UP * y1
	for v: Array in [[a, u0, 0.0], [b, u1, 0.0], [e, u1, 1.0], [a, u0, 0.0], [e, u1, 1.0], [f, u0, 1.0]]:
		st.set_color(c)
		st.set_uv(Vector2(v[1], v[2]))
		st.add_vertex(v[0])
