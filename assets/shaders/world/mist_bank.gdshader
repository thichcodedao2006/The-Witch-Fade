// Màn sương ranh giới (MistBank): nhiều lớp chồng nhau, vật càng ở sâu càng mờ.
// UV.x = mét dọc đường sương, UV.y = 0..1 theo chiều cao (lớp đứng) hoặc bề ngang (lớp nằm).
// UV2.x = lệch pha của lớp, UV2.y = độ hiện ở hai đầu. COLOR.r = 1 lớp đứng / 0 lớp nằm, COLOR.g = độ đậm của lớp.
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;

uniform vec4 mist_color : source_color = vec4(0.62, 0.69, 0.67, 1.0);
uniform float density : hint_range(0.0, 1.0) = 0.5;
/// Cỡ của lớp theo mét (chiều cao, bề ngang), để đám sương không bị kéo méo.
uniform vec2 extent = vec2(12.0, 10.0);
uniform float drift_speed = 0.35;
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;

void fragment() {
	bool upright = COLOR.r > 0.5;
	vec2 m = vec2(UV.x, UV.y * (upright ? extent.x : extent.y));
	float t = TIME * drift_speed;
	float n = texture(noise_tex, (m + vec2(t, 0.0)) / 34.0 + UV2.x).r * 0.65;
	n += texture(noise_tex, (m + vec2(-t * 1.7, t * 0.3)) / 15.0 + UV2.x * 2.7).r * 0.35;
	n = smoothstep(0.25, 0.75, n);
	float shape;
	if (upright) {
		// Chân tan dần vào đất, đỉnh cuộn thành ngọn.
		shape = smoothstep(0.0, 0.16, UV.y) * (1.0 - smoothstep(0.55, 1.0, UV.y + (0.5 - n) * 0.45));
	} else {
		shape = smoothstep(0.0, 0.22, UV.y + (n - 0.5) * 0.12) * (1.0 - smoothstep(0.85, 1.0, UV.y));
	}
	ALBEDO = mist_color.rgb;
	ALPHA = clamp(shape * mix(0.6, 1.15, n) * density * COLOR.g * UV2.y, 0.0, 1.0);
}
