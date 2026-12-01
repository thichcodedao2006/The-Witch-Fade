shader_type spatial;
render_mode diffuse_toon, specular_toon;

// Shader nhịp thở sinh học cho Kén Ấu Trùng phát sáng & Nấm Dạ Quang trong hang ong.

uniform vec4 base_color : source_color = vec4(0.85, 0.72, 0.35, 1.0);
uniform vec4 glow_color : source_color = vec4(1.0, 0.85, 0.38, 1.0);
uniform float pulse_speed : hint_range(0.2, 4.0, 0.1) = 1.6;
uniform float min_emission : hint_range(0.0, 2.0, 0.05) = 0.35;
uniform float max_emission : hint_range(0.0, 3.0, 0.05) = 1.25;
uniform float rim_power : hint_range(0.5, 6.0, 0.1) = 2.2;
uniform float roughness_val : hint_range(0.1, 1.0, 0.05) = 0.35;

varying vec3 world_pos;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	// Nhịp phập phồng rất nhẹ như kén đang thở
	float phase = TIME * pulse_speed + world_pos.x * 0.7 + world_pos.z * 0.5;
	float breath = sin(phase) * 0.018;
	VERTEX += NORMAL * breath;
}

void fragment() {
	float phase = TIME * pulse_speed + world_pos.x * 0.7 + world_pos.z * 0.5;
	float pulse = 0.5 + 0.5 * sin(phase);
	float fres = pow(1.0 - clamp(abs(dot(normalize(NORMAL), VIEW)), 0.0, 1.0), rim_power);

	vec3 vcol = COLOR.rgb;
	vec3 alb = base_color.rgb * vcol;
	float emit = mix(min_emission, max_emission, pulse * 0.65 + fres * 0.55);

	ALBEDO = alb;
	ROUGHNESS = roughness_val;
	SPECULAR = 0.4;
	EMISSION = glow_color.rgb * vcol * emit;
}
