// Đèn cửa sổ nhấp nháy: mỗi ô cửa (theo lưới) có nhịp riêng, cộng sáng (blend_add) lên tranh nền.
shader_type canvas_item;
render_mode blend_add;

uniform float base_strength : hint_range(0.0, 2.0) = 0.35;
uniform float flicker_strength : hint_range(0.0, 2.0) = 0.3;
uniform float speed = 1.6;
// Số ô theo chiều ngang/dọc để chia nhịp (≈ kích thước 1 cụm cửa).
uniform vec2 cells = vec2(96.0, 54.0);

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }

void fragment() {
	vec4 tex = texture(TEXTURE, UV);
	vec2 cell = floor(UV * cells);
	float h = hash(cell);
	float t = TIME * speed * (0.6 + h);
	// Dao động chậm + thỉnh thoảng chập chờn nhanh như ngọn nến.
	float wave = 0.5 + 0.5 * sin(t + h * 6.2831);
	float jitter = step(0.93, fract(sin(floor(TIME * 9.0 + h * 50.0)) * 9187.3)) * 0.5;
	float k = base_strength + flicker_strength * (wave - jitter);
	COLOR = vec4(tex.rgb * tex.a * max(k, 0.0), tex.a);
}
