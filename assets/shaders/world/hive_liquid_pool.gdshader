shader_type spatial;
render_mode diffuse_toon, specular_toon;

// Mặt hồ mật ong / hồ dịch độc gợn sóng & sủi bọt nhẹ trong hang ong.

uniform vec4 color_core : source_color = vec4(0.95, 0.56, 0.08, 1.0);
uniform vec4 color_edge : source_color = vec4(1.0, 0.82, 0.28, 1.0);
uniform vec4 color_bubble : source_color = vec4(1.0, 0.96, 0.68, 1.0);
uniform float ripple_speed : hint_range(0.05, 2.0, 0.05) = 0.45;
uniform float emission_strength : hint_range(0.0, 2.5, 0.05) = 0.65;
uniform float roughness_val : hint_range(0.05, 1.0, 0.05) = 0.14;
uniform float bubble_density : hint_range(0.0, 1.0, 0.05) = 0.45;

varying vec3 world_pos;

float hash21(vec2 p) {
	p = fract(p * vec2(234.34, 435.345));
	p += dot(p, p + 34.23);
	return fract(p.x * p.y);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(hash21(i), hash21(i + vec2(1.0, 0.0)), u.x),
		mix(hash21(i + vec2(0.0, 1.0)), hash21(i + vec2(1.0, 1.0)), u.x),
		u.y
	);
}

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float t = TIME * ripple_speed;
	float wave = sin(world_pos.x * 1.4 + t * 2.2) * cos(world_pos.z * 1.4 - t * 1.8);
	VERTEX.y += wave * 0.025;
}

void fragment() {
	float t = TIME * ripple_speed;
	// Lượng tử hóa nhẹ theo world XZ để giữ nét pixel-art
	vec2 p = floor(world_pos.xz * 7.5) / 7.5;

	float n1 = vnoise(p * 0.65 + vec2(t * 0.45, -t * 0.35));
	float n2 = vnoise(p * 1.35 + vec2(-t * 0.3, t * 0.55));
	float swirl = n1 * 0.6 + n2 * 0.4;

	// Gợn sóng vòng nhẹ từ UV tâm (UV = 0.5, 0.5 là giữa hồ)
	float dist_c = length(UV - vec2(0.5)) * 2.0;
	float ring = sin(dist_c * 14.0 - t * 4.5 + swirl * 3.0) * 0.5 + 0.5;
	float rim_mask = smoothstep(0.62, 0.96, dist_c);

	vec3 col = mix(color_core.rgb, color_edge.rgb, clamp(swirl * 0.55 + ring * 0.25 + rim_mask * 0.55, 0.0, 1.0));

	// Bọt khí sủi nhấp nháy trên mặt hồ
	vec2 cell = floor(p * 1.6);
	vec2 local = fract(p * 1.6) - 0.5;
	float rnd = hash21(cell);
	float phase = fract(TIME * (0.35 + rnd * 0.45) + rnd * 6.28);
	float b_rad = mix(0.06, 0.28, phase);
	float b_ring = smoothstep(b_rad + 0.06, b_rad, length(local)) * (1.0 - smoothstep(b_rad - 0.08, b_rad - 0.02, length(local)));
	float b_fade = sin(phase * 3.14159);
	float bubble = b_ring * b_fade * step(1.0 - bubble_density, rnd);

	col = mix(col, color_bubble.rgb, clamp(bubble * 0.9, 0.0, 1.0));

	ALBEDO = col;
	ROUGHNESS = roughness_val;
	SPECULAR = 0.65;
	EMISSION = col * (emission_strength + bubble * 0.6);
}
