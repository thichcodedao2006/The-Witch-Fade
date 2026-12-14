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

group_uniforms SeeThrough;
uniform bool enable_see_through = true;
// 0.0 = ẩn hoàn toàn kén ấu trùng khi nằm trong vùng xuyên thấu phía trước nhân vật
uniform float fade_opacity : hint_range(0.0, 1.0, 0.02) = 0.0;
uniform float cutout_radius : hint_range(1.5, 16.0, 0.25) = 9.5;
uniform float view_slope : hint_range(0.5, 3.0, 0.01) = 1.732;

global uniform vec3 player_world_pos;

varying vec3 world_pos;
varying float v_is_ortho;

float bayer4(vec2 p) {
	int x = int(mod(p.x, 4.0));
	int y = int(mod(p.y, 4.0));
	int i = x + y * 4;
	float m[16] = float[16](
		0.0, 8.0, 2.0, 10.0,
		12.0, 4.0, 14.0, 6.0,
		3.0, 11.0, 1.0, 9.0,
		15.0, 7.0, 13.0, 5.0
	);
	return (m[i] + 0.5) / 16.0;
}

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_is_ortho = step(0.5, PROJECTION_MATRIX[3][3]);
	// Nhịp phập phồng rất nhẹ như kén đang thở
	float phase = TIME * pulse_speed + world_pos.x * 0.7 + world_pos.z * 0.5;
	float breath = sin(phase) * 0.018;
	VERTEX += NORMAL * breath;
}

void fragment() {
	if (enable_see_through && v_is_ortho < 0.5) {
		vec3 p = player_world_pos;
		float in_front = smoothstep(0.25, 1.45, world_pos.z - p.z);
		float above_feet = smoothstep(-0.35, 0.45, world_pos.y - p.y);
		if (in_front > 0.001 && above_feet > 0.001) {
			float player_mid_y = p.y + 1.1;
			float proj_z = world_pos.z - (world_pos.y - player_mid_y) * view_slope;
			float dx = (world_pos.x - p.x) * 0.84;
			float dz = (proj_z - p.z) * 0.62;
			float dist = length(vec2(dx, dz));
			float cover = 1.0 - smoothstep(cutout_radius * 0.56, cutout_radius, dist);
			float fade = cover * in_front * above_feet;
			if (fade > 0.01 && bayer4(FRAGCOORD.xy) > mix(1.0, fade_opacity, fade)) {
				discard;
			}
		}
	}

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
