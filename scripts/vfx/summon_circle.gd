class_name SummonCircle
extends Node3D

## Vòng tròn triệu hồi vẽ bằng shader, nằm phẳng trên mặt đất.
@export var radius := 1.6
@export var color := Color(0.62, 0.42, 1.0)
@export var spin_speed := 0.6

const SHADER_CODE := """
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;
uniform vec4 color : source_color = vec4(0.62, 0.42, 1.0, 1.0);
uniform float intensity = 0.0;
uniform float spin = 0.0;
void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float a = atan(p.y, p.x) + spin;
	float m = smoothstep(0.035, 0.0, abs(r - 0.93));
	m += smoothstep(0.025, 0.0, abs(r - 0.72));
	float band = step(0.75, r) * step(r, 0.90);
	m += band * step(0.55, fract(a * 4.0)) * step(0.3, fract(r * 9.0)) * 0.7;
	float star = 0.0;
	for (int i = 0; i < 6; i++) {
		float ang = float(i) * 1.0472 - spin * 1.5;
		star += smoothstep(0.02, 0.0, abs(dot(p, vec2(cos(ang), sin(ang))) - 0.36));
	}
	m += star * step(r, 0.72);
	m += exp(-r * 3.5) * 0.35;
	ALBEDO = color.rgb;
	ALPHA = clamp(m, 0.0, 1.0) * step(r, 1.0) * intensity;
}
"""

var _mat: ShaderMaterial
var _spin := 0.0
var _intensity := 0.0

func _ready() -> void:
	var mesh := PlaneMesh.new()
	mesh.size = Vector2.ONE * radius * 2.0
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position.y = 0.04
	var sh := Shader.new()
	sh.code = SHADER_CODE
	_mat = ShaderMaterial.new()
	_mat.shader = sh
	_mat.set_shader_parameter("color", color)
	mi.material_override = _mat
	add_child(mi)
	scale = Vector3.ONE * 0.6
	_set_intensity(0.0)

func _process(delta: float) -> void:
	_spin += spin_speed * delta
	_mat.set_shader_parameter("spin", _spin)

func open(duration := 0.8) -> void:
	var tw := create_tween().set_parallel(true).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(self, "scale", Vector3.ONE, duration)
	tw.tween_method(_set_intensity, _intensity, 1.0, duration)
	await tw.finished

func close(duration := 0.8) -> void:
	var tw := create_tween().set_parallel(true).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	tw.tween_property(self, "scale", Vector3.ONE * 1.2, duration)
	tw.tween_method(_set_intensity, _intensity, 0.0, duration)
	await tw.finished
	queue_free()

func _set_intensity(v: float) -> void:
	_intensity = v
	_mat.set_shader_parameter("intensity", v)
