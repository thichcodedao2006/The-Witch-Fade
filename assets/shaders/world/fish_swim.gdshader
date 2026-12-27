// res://assets/shaders/world/fish_swim.gdshader
// Cá bơi vòng trong bể của sạp cá: xoay các đỉnh quanh tâm bể, màu lấy từ màu đỉnh.
shader_type spatial;
render_mode cull_disabled, shadows_disabled;
#include "res://assets/shaders/world/see_through_fade.gdshaderinc"

// Tâm bể theo XZ của model, tốc độ bơi (radian mỗi giây).
uniform vec2 tank_center = vec2(0.0);
uniform float swim_speed = 0.5;

varying float v_fade;

void vertex() {
	v_fade = see_through_amount(MODEL_MATRIX);
	float a = TIME * swim_speed;
	mat2 r = mat2(vec2(cos(a), -sin(a)), vec2(sin(a), cos(a)));
	VERTEX.xz = r * (VERTEX.xz - tank_center) + tank_center;
	VERTEX.y += sin(TIME * 1.7 + a) * 0.012;
	NORMAL.xz = r * NORMAL.xz;
}

void fragment() {
	if (see_through_cut(v_fade, FRAGCOORD.xy)) {
		discard;
	}
	ALBEDO = COLOR.rgb;
	ROUGHNESS = 0.6;
}
