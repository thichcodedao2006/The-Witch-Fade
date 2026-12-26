shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_mix;

// Vết nứt, vòng chấm và mảng đất sẫm của Rễ Trói. Mesh do RootGroundMark dựng, nằm phẳng trên mặt đất.
// UV.x = vị trí dọc nét (0 = đầu nét, 1 = cuối nét). COLOR.r = 1: lõi xanh, 0: viền đất. COLOR.a = độ đậm.

uniform vec4 dark_color : source_color = vec4(0.169, 0.129, 0.098, 1.0);
uniform vec4 core_color : source_color = vec4(0.498, 0.682, 0.298, 1.0);
// Đã vẽ tới đâu (0 → 1).
uniform float grow : hint_range(0.0, 1.0) = 1.0;
// Phần chưa vẽ tới hiện mờ chừng này (0 = ẩn hẳn).
uniform float ahead : hint_range(0.0, 1.0) = 0.0;
// 1 = lõi xanh, 0 = lõi tắt, chỉ còn vết đất.
uniform float glow : hint_range(0.0, 1.0) = 1.0;
uniform float fade : hint_range(0.0, 1.0) = 1.0;

// Làm tối toàn cảnh (ulti, cutscene), như các sprite khác.
global uniform float world_dim;

void fragment() {
	float shown = UV.x <= grow ? 1.0 : ahead;
	ALBEDO = mix(dark_color.rgb, core_color.rgb, COLOR.r * glow) * (1.0 - world_dim);
	ALPHA = COLOR.a * shown * fade;
}
