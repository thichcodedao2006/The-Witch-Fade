shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;

// Bóng mây đen GĐ3 đổ xuống đất (StagStormSky): noise theo tọa độ thế giới nên mặt phẳng dời theo boss
// mà bóng không trượt; trôi theo gió, nhạt quanh boss, mờ dần ở mép mặt phẳng.

uniform float density : hint_range(0.0, 1.0) = 0.0;
uniform float strength = 0.42;
/// Số ô noise mỗi mét.
uniform float shadow_scale = 0.135;
uniform vec2 wind = vec2(-0.035, -0.02);
uniform vec3 gap_world = vec3(0.0);
/// Bán kính (m) vùng bóng nhạt quanh boss.
uniform float gap_m = 6.0;
uniform float half_size = 30.0;

varying vec3 wp;
varying vec2 lp;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float vnoise(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), u.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), u.x), u.y);
}
float fbm(vec2 p) {
	float a = 0.5, s = 0.0, n = 0.0;
	for (int i = 0; i < 5; i++) { s += a * vnoise(p); n += a; p = p * 2.03 + vec2(17.3, 9.1); a *= 0.52; }
	return s / n;
}

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	lp = VERTEX.xz;
}

void fragment() {
	// lệch so với mây (mặt trời chếch) nên bóng không trùng mây phía trên
	float n = fbm(wp.xz * shadow_scale + vec2(2.1, 3.4) + wind * TIME);
	float a = smoothstep(0.48, 0.64, n);
	float gap = mix(0.25, 1.0, smoothstep(gap_m * 0.4, gap_m, distance(wp.xz, gap_world.xz)));
	float edge = 1.0 - smoothstep(half_size * 0.75, half_size, max(abs(lp.x), abs(lp.y)));
	ALBEDO = vec3(0.02, 0.0, 0.05);
	ALPHA = a * strength * density * gap * edge;
}
