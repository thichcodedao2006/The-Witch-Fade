shader_type canvas_item;
render_mode unshaded;

uniform sampler2D screen_texture : hint_screen_texture, filter_linear, repeat_disable;

group_uniforms Vung;
// Đo từ mép trên (0) xuống mép dưới (1).
// Mờ tối đa ở trên fade_end, hết mờ từ fade_start trở xuống.
uniform float fade_end : hint_range(0.0, 1.0) = 0.0;
uniform float fade_start : hint_range(0.0, 1.0) = 0.2;
// > 1: hiệu ứng dồn sát mép trên; < 1: lan xuống sâu hơn.
uniform float curve : hint_range(0.3, 4.0) = 1.5;

group_uniforms Lam_mo;
// Bán kính mờ tính bằng pixel game, tại mép trên.
uniform float blur_radius : hint_range(0.0, 8.0) = 2.0;
uniform vec2 game_resolution = vec2(480.0, 270.0);
// Lấy mẫu theo lưới pixel game → mờ "khối", hợp pixel art hơn mờ mịn.
uniform bool pixel_snap = true;

group_uniforms Khong_khi;
uniform vec4 haze_color : source_color = vec4(0.78, 0.86, 0.95, 1.0);
uniform float haze_amount : hint_range(0.0, 1.0) = 0.25;
uniform float desaturate : hint_range(0.0, 1.0) = 0.2;

// Chỉnh màu toàn màn hình theo hướng dark fantasy: bóng tối ngả lạnh, vùng sáng ngả ấm.
// Mặc định trung tính (không đổi hình) để các nơi khác dùng shader này không bị ảnh hưởng.
group_uniforms Chinh_mau;
uniform vec4 shadow_tint : source_color = vec4(0.5, 0.5, 0.5, 1.0);
uniform vec4 highlight_tint : source_color = vec4(0.5, 0.5, 0.5, 1.0);
// 0.5 = trung tính. Màu tint lệch khỏi xám bao nhiêu thì cộng/trừ vào kênh tương ứng bấy nhiêu.
uniform float split_strength : hint_range(0.0, 1.0) = 0.0;
// Điểm luma chia vùng tối / vùng sáng.
uniform float split_balance : hint_range(0.05, 0.95) = 0.5;
uniform float grade_saturation : hint_range(0.0, 2.0) = 1.0;
uniform float grade_contrast : hint_range(0.5, 2.0) = 1.0;
uniform float grade_brightness : hint_range(0.5, 1.5) = 1.0;

group_uniforms Vignette;
uniform vec4 vignette_color : source_color = vec4(0.04, 0.03, 0.05, 1.0);
uniform float vignette_strength : hint_range(0.0, 1.0) = 0.0;
// Bán kính vùng sáng giữa màn hình (theo trục ngắn), và độ mềm của mép tối.
uniform float vignette_radius : hint_range(0.0, 1.5) = 0.75;
uniform float vignette_softness : hint_range(0.01, 1.5) = 0.6;

group_uniforms Kiem_tra;
// Tô đỏ vùng bị ảnh hưởng để canh fade_start / fade_end.
uniform bool debug_mask = false;
group_uniforms;

const int TAPS = 12;

vec2 snap(vec2 uv) {
	return pixel_snap ? (floor(uv * game_resolution) + 0.5) / game_resolution : uv;
}

vec3 color_grade(vec3 col) {
	col *= grade_brightness;
	col = (col - 0.5) * grade_contrast + 0.5;
	float luma = dot(col, vec3(0.299, 0.587, 0.114));
	col = mix(vec3(luma), col, grade_saturation);
	// Split-tone: trọng số vùng tối/sáng theo luma, cộng độ lệch của tint so với xám trung tính.
	float hi = smoothstep(split_balance - 0.35, split_balance + 0.35, luma);
	vec3 tint = mix(shadow_tint.rgb - 0.5, highlight_tint.rgb - 0.5, hi);
	col += tint * split_strength;
	return clamp(col, 0.0, 1.0);
}

vec3 apply_vignette(vec3 col, vec2 uv, vec2 pixel_size) {
	if (vignette_strength <= 0.0) {
		return col;
	}
	// Chuẩn hóa theo tỉ lệ khung hình để vignette tròn, không bị kéo dẹt.
	float aspect = pixel_size.y / pixel_size.x;
	vec2 d = (uv - 0.5) * vec2(aspect, 1.0) * 2.0;
	float v = smoothstep(vignette_radius, vignette_radius + vignette_softness, length(d));
	return mix(col, vignette_color.rgb, v * vignette_strength);
}

void fragment() {
	float t = 1.0 - smoothstep(fade_end, fade_start, SCREEN_UV.y);
	t = pow(t, curve);

	vec3 col = texture(screen_texture, SCREEN_UV).rgb;
	if (t > 0.001) {
		// Blur đĩa: 12 điểm xếp theo góc vàng, bán kính tăng dần về phía mép trên
		if (blur_radius > 0.0) {
			vec2 step_uv = blur_radius * t / game_resolution;
			vec3 sum = col;
			for (int i = 0; i < TAPS; i++) {
				float a = float(i) * 2.39996;
				float r = sqrt((float(i) + 0.5) / float(TAPS));
				sum += texture(screen_texture, snap(SCREEN_UV + vec2(cos(a), sin(a)) * r * step_uv)).rgb;
			}
			col = sum / float(TAPS + 1);
		}
		// Không khí: bớt bão hòa rồi ám màu trời
		float luma = dot(col, vec3(0.299, 0.587, 0.114));
		col = mix(col, vec3(luma), desaturate * t);
		col = mix(col, haze_color.rgb, haze_amount * t);
	}
	col = color_grade(col);
	col = apply_vignette(col, SCREEN_UV, SCREEN_PIXEL_SIZE);
	if (debug_mask) {
		col = mix(col, vec3(1.0, 0.0, 0.0), t * 0.6);
	}
	COLOR = vec4(col, 1.0);
}