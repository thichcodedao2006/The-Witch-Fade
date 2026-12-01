shader_type spatial;
render_mode cull_disabled, diffuse_toon, specular_toon;

// Thác mật ong / thác dịch độc chảy giữa các tầng trong hang ong.
// UV.x = ngang (0..1), UV.y = dọc (0 đỉnh thác -> 1 chân thác).

uniform vec4 color_top : source_color = vec4(1.0, 0.78, 0.22, 1.0);
uniform vec4 color_mid : source_color = vec4(0.92, 0.56, 0.08, 1.0);
uniform vec4 color_deep : source_color = vec4(0.62, 0.28, 0.03, 1.0);
uniform vec4 color_foam : source_color = vec4(1.0, 0.94, 0.62, 1.0);
uniform float flow_speed : hint_range(0.05, 2.5, 0.05) = 0.42;
uniform float emission_strength : hint_range(0.0, 2.5, 0.05) = 0.55;
uniform float wave_height : hint_range(0.0, 0.2, 0.005) = 0.04;
uniform float roughness_val : hint_range(0.05, 1.0, 0.05) = 0.18;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
}

void vertex() {
	float t = TIME * flow_speed;
	float w = sin((UV.y * 6.0 - t * 3.2) + UV.x * 4.5);
	VERTEX += NORMAL * w * wave_height;
}

void fragment() {
	float t = TIME * flow_speed;
	// Lượng tử hóa nhẹ UV theo kiểu pixel-art để đồng bộ mỹ thuật game
	vec2 q_uv = floor(UV * vec2(24.0, 48.0)) / vec2(24.0, 48.0);

	float n1 = vnoise(vec2(q_uv.x * 5.0, q_uv.y * 3.5 - t * 2.4));
	float n2 = vnoise(vec2(q_uv.x * 9.0 + 1.7, q_uv.y * 6.0 - t * 3.6));
	float body = n1 * 0.65 + n2 * 0.35;

	vec3 col = mix(color_top.rgb, color_mid.rgb, smoothstep(0.05, 0.45, q_uv.y));
	col = mix(col, color_deep.rgb, smoothstep(0.42, 0.78, body) * 0.65);

	// Vệt sánh chảy dọc
	float streak = vnoise(vec2(q_uv.x * 11.0, q_uv.y * 2.2 - t * 4.2));
	float streak_mask = smoothstep(0.68, 0.80, streak) * 0.65;

	// Bọt ở đỉnh thác, chân thác và 2 mép
	float fn = vnoise(vec2(q_uv.x * 8.0, q_uv.y * 4.0 - t * 2.8));
	float top_f = 1.0 - smoothstep(0.0, 0.14, UV.y);
	float bot_f = smoothstep(0.80, 1.0, UV.y);
	float side_f = (1.0 - smoothstep(0.0, 0.10, min(UV.x, 1.0 - UV.x))) * 0.55;
	float edge = max(max(top_f, bot_f), side_f);
	float foam = smoothstep(0.55 - edge * 0.52, 0.72 - edge * 0.52, fn) * step(0.08, edge);

	col = mix(col, color_foam.rgb, clamp(max(foam, streak_mask), 0.0, 1.0));

	float fres = pow(1.0 - clamp(abs(dot(normalize(NORMAL), VIEW)), 0.0, 1.0), 2.5);
	col = mix(col, color_foam.rgb, fres * 0.28);

	ALBEDO = col;
	ROUGHNESS = roughness_val;
	SPECULAR = 0.55;
	EMISSION = col * emission_strength;
}
