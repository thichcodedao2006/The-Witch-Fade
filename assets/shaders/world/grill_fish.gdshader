shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled;

// ====================================================================
// Con cá đang nướng: mỗi mặt quanh trục X đổi màu theo độ chín riêng
// (tươi → tái → vàng → sém → đen). Màu phẳng, không đèn, không vân và không có
// gì tự chạy: đậm nhạt trên thân cá chỉ nói lên độ chín.
// Màu đỉnh: RGB = màu tươi (sRGB), A = bộ phận (0 thân · 0,39 vây · 0,78 mắt).
// ====================================================================

// Map Mộc có bộ lọc màu rất gắt (ACES, tăng tương phản, chỉnh màu ở lớp cuối): để nguyên thì
// lưng cá đen kịt, cá vàng thành cam chói. on_screen() đổi "màu muốn thấy trên màn hình" thành
// màu cần đưa vào, khớp từ 243 ô màu đo trong wood.tscn (sai số trung bình dưới 0,01).
// Đổi bộ lọc của map hoặc đặt bếp ở map khác thì phải đo lại.

uniform float heat[24];
uniform float burn_at = 1.31;

varying float v_heat;
varying vec4 v_raw;

vec3 on_screen(vec3 c) {
	vec3 q = c * c;
	return vec3(
		0.189 + dot(c, vec3(0.342, -0.040, -0.006)) + dot(q, vec3(0.187, -0.071, -0.006)),
		0.156 + dot(c, vec3(0.006, 0.370, -0.003)) + dot(q, vec3(-0.025, 0.145, -0.001)),
		0.106 + dot(c, vec3(0.012, 0.021, 0.489)) + dot(q, vec3(-0.013, -0.040, 0.111)));
}

void vertex() {
	float side = fract(atan(VERTEX.z, VERTEX.y) / TAU + 1.0) * 24.0;
	int i = int(side) % 24;
	v_heat = mix(heat[i], heat[(i + 1) % 24], fract(side));
	v_raw = COLOR;
}

void fragment() {
	vec3 raw = pow(v_raw.rgb, vec3(2.2));
	raw *= 1.08 / (1.0 + 0.55 * dot(raw, vec3(0.3, 0.6, 0.1)));
	float q = burn_at - 0.10;
	vec3 coal = vec3(0.022, 0.016, 0.014);
	vec3 col = mix(raw, vec3(0.68, 0.56, 0.43), 0.84 * smoothstep(0.12, 0.40, v_heat));
	col = mix(col, vec3(0.80, 0.300, 0.036), smoothstep(0.46, 0.72, v_heat));
	col = mix(col, vec3(0.27, 0.076, 0.016), smoothstep(q - 0.20, q + 0.02, v_heat));
	col = mix(col, coal, smoothstep(q + 0.05, q + 0.22, v_heat));
	if (v_raw.a > 0.59) {
		vec3 eye = mix(vec3(0.78, 0.72, 0.60), coal, smoothstep(burn_at, burn_at + 0.2, v_heat));
		col = mix(raw, eye, smoothstep(0.25, 0.6, v_heat));
	}
	float rim = 1.0 - abs(dot(normalize(NORMAL), VIEW));
	col = clamp(col * vec3(1.02, 0.94, 0.84) * (1.0 - 0.46 * rim * rim), 0.0, 1.0);
	ALBEDO = on_screen(pow(col, vec3(1.0 / 2.2)));
}
