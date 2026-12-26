// res://assets/shaders/world/glow_fade.gdshader
// Phần tự sáng của nhà (than hồng, cửa sổ, đèn) và ngọn lửa trong lò. Mờ cùng căn nhà khi che người chơi.
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
#include "res://assets/shaders/world/see_through_fade.gdshaderinc"

// Bật = vẽ ngọn lửa cháy trên tấm phẳng (UV 0..1, màu đỏ của đỉnh = độ lệch nhịp). Tắt = dùng màu đỉnh.
uniform bool flame = false;

varying float v_fade;

void vertex() {
	v_fade = see_through_amount(MODEL_MATRIX);
}

void fragment() {
	if (see_through_cut(v_fade, FRAGCOORD.xy)) {
		discard;
	}
	vec3 c = COLOR.rgb;
	if (flame) {
		// Lửa kiểu pixel: chia tấm thành ô 22 × 26 rồi cắt theo hình ngọn lửa đung đưa.
		float t = TIME * 2.6 + COLOR.r * 6.0;
		vec2 p = floor(vec2(UV.x, 1.0 - UV.y) * vec2(22.0, 26.0)) / vec2(22.0, 26.0);
		float h = p.y;
		float x = (p.x - 0.5) * 2.0 + sin(h * 6.0 - t * 1.7) * 0.18 * h + sin(h * 13.0 - t * 2.9) * 0.08 * h;
		float k = 0.72 + 0.28 * sin(p.x * 11.0 + t) * sin(p.x * 5.0 - t * 1.3);
		float d = (1.0 - h / k) - abs(x) * 0.95;
		if (d < 0.0) {
			discard;
		}
		c = d > 0.42 ? vec3(1.0, 0.93, 0.55) : (d > 0.2 ? vec3(1.0, 0.66, 0.12) : vec3(0.93, 0.27, 0.04));
	}
	ALBEDO = c;
}
