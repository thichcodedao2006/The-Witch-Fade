shader_type spatial;
render_mode cull_disabled, diffuse_toon, specular_toon, depth_draw_never;

// Màn nước trụ parabol cho đài phun nước làng giao thương (The Witch Fade).
// UV.x: 0..1 quấn quanh chu vi (chỉ nhân bội số nguyên để liền mạch 360°).
// UV.y: 0 ở mép tràn đĩa trên -> 1 ở mặt nước bồn dưới (đã chuẩn hóa theo độ dài cung).

group_uniforms Colors;
uniform vec4 color_top : source_color = vec4(0.56, 0.80, 0.94, 1.0);
uniform vec4 color_mid : source_color = vec4(0.32, 0.58, 0.84, 1.0);
uniform vec4 color_deep : source_color = vec4(0.18, 0.40, 0.68, 1.0);
uniform vec4 color_foam : source_color = vec4(0.95, 0.985, 1.0, 1.0);
uniform vec4 color_rim : source_color = vec4(0.84, 0.95, 1.0, 1.0);

group_uniforms Transparency;
uniform float alpha_body : hint_range(0.0, 1.0, 0.02) = 0.46;
uniform float alpha_foam : hint_range(0.0, 1.0, 0.02) = 0.84;

group_uniforms Flow;
uniform float flow_speed : hint_range(0.0, 3.0, 0.01) = 0.48;
uniform float distortion_strength : hint_range(0.0, 0.08, 0.002) = 0.018;
uniform vec2 body_scale = vec2(4.0, 0.75);
uniform float body_contrast : hint_range(0.0, 1.0, 0.05) = 0.70;

group_uniforms Streaks;
uniform vec2 streak_scale = vec2(8.0, 0.34);
uniform float streak_threshold : hint_range(0.0, 1.0, 0.01) = 0.56;
uniform float streak_softness : hint_range(0.0, 0.3, 0.01) = 0.14;
uniform float streak_opacity : hint_range(0.0, 1.0, 0.05) = 0.72;

group_uniforms Foam;
uniform float top_foam_size : hint_range(0.0, 0.4, 0.01) = 0.12;
uniform float top_foam_strength : hint_range(0.0, 1.0, 0.02) = 0.36;
uniform float bottom_foam_size : hint_range(0.0, 0.4, 0.01) = 0.16;
uniform float bottom_foam_strength : hint_range(0.0, 1.0, 0.02) = 0.58;
uniform float foam_softness : hint_range(0.0, 0.4, 0.01) = 0.16;

group_uniforms Shading;
uniform float rim_strength : hint_range(0.0, 1.0, 0.05) = 0.28;
uniform float rim_power : hint_range(0.5, 8.0, 0.1) = 2.8;
uniform float emission_strength : hint_range(0.0, 1.0, 0.02) = 0.07;

group_uniforms Waves;
// Biến dạng đỉnh nhẹ theo chiều dọc & chu vi, ghim chặt ở mép trên (UV.y = 0) để không tạo sọc ngang.
uniform float wave_height : hint_range(0.0, 0.08, 0.002) = 0.014;

group_uniforms;
uniform sampler2D noise_texture : hint_default_white, filter_linear_mipmap, repeat_enable;

void vertex() {
	float t = TIME * flow_speed;
	// Ghim cứng mép trên (UV.y = 0) vào miệng chậu và tăng dần độ gợn khi rơi xuống
	float pin = smoothstep(0.0, 0.18, UV.y);
	// Dùng 2 lớp noise lệch pha theo chu vi nguyên (3.0 & 6.0) thay vì sin ngang để triệt tiêu horizontal banding
	float n1 = textureLod(noise_texture, vec2(UV.x * 3.0, UV.y * 0.55 - t * 0.9), 0.0).r;
	float n2 = textureLod(noise_texture, vec2(UV.x * 6.0 + 0.31, UV.y * 0.9 - t * 1.35), 0.0).r;
	float disp = ((n1 * 0.65 + n2 * 0.35) - 0.5) * 2.0;
	VERTEX += NORMAL * disp * wave_height * pin;
}

void fragment() {
	float t = TIME * flow_speed;

	// Méo UV mềm tạo cảm giác sợi nước đan xen tự nhiên
	float dx = texture(noise_texture, vec2(UV.x * 3.0, UV.y * 0.8 - t * 0.75)).r;
	float dy = texture(noise_texture, vec2(UV.x * 3.0 + 0.41, UV.y * 0.8 - t * 0.75 + 0.27)).r;
	vec2 uv = UV + (vec2(dx, dy) - 0.5) * 2.0 * distortion_strength;

	// Thân nước chuyển màu mượt từ đỉnh xuống đáy
	float b1 = texture(noise_texture, uv * body_scale + vec2(0.0, -t)).r;
	float b2 = texture(noise_texture, uv * body_scale * vec2(2.0, 1.5) + vec2(0.37, -t * 1.45)).r;
	float body = (b1 + b2) * 0.5;
	vec3 base = mix(color_top.rgb, color_mid.rgb, smoothstep(0.05, 0.45, UV.y));
	base = mix(base, color_deep.rgb, smoothstep(0.38, 0.75, body) * body_contrast);

	// Các vệt bọt mảnh kéo dọc liên tục
	float s1 = texture(noise_texture, uv * streak_scale + vec2(0.0, -t * 1.65)).r;
	float s2 = texture(noise_texture, uv * streak_scale * vec2(1.0, 1.35) + vec2(0.53, -t * 2.15)).r;
	float s = s1 * 0.6 + s2 * 0.4;
	// Mép trên các vệt bắt đầu dịu dần thay vì cắt ngang đột ngột
	float streak_env = smoothstep(0.0, 0.12, UV.y);
	float streak = smoothstep(streak_threshold, streak_threshold + streak_softness, s) * streak_opacity * streak_env;

	// Bọt mềm ở mép trên & chân thác, xé lẻ bằng noise kéo dọc để không thành dải trắng cứng
	float fn_top = texture(noise_texture, vec2(uv.x * 6.0, uv.y * 0.9 - t * 1.3)).r;
	float fn_bot = texture(noise_texture, vec2(uv.x * 5.0 + 0.23, uv.y * 1.2 - t * 1.1)).r;

	float top_ramp = (1.0 - smoothstep(0.0, top_foam_size, UV.y)) * smoothstep(0.0, 0.035, UV.y);
	float top_foam = smoothstep(0.32, 0.32 + foam_softness, fn_top * 0.65 + top_ramp * 0.55) * top_ramp * top_foam_strength;

	float bot_ramp = smoothstep(1.0 - bottom_foam_size, 1.0, UV.y);
	float bot_foam = smoothstep(0.28, 0.28 + foam_softness, fn_bot * 0.60 + bot_ramp * 0.60) * bot_ramp * bottom_foam_strength;

	float foam_mix = clamp(max(max(top_foam, bot_foam), streak), 0.0, 0.92);
	vec3 color = mix(base, color_foam.rgb, foam_mix);

	// Viền sáng fresnel dịu ở hai bên khối trụ
	float fres = pow(1.0 - clamp(abs(dot(normalize(NORMAL), VIEW)), 0.0, 1.0), rim_power);
	color = mix(color, color_rim.rgb, fres * rim_strength);

	// Mép tràn trên cùng & mép chìm dưới mặt nước mờ nhẹ để nối mượt vào đá và hồ
	float edge_fade_top = smoothstep(0.0, 0.05, UV.y);
	float edge_fade_bot = 1.0 - smoothstep(0.95, 1.0, UV.y) * 0.35;
	float alpha = clamp(mix(alpha_body, alpha_foam, foam_mix) + fres * 0.14, 0.0, 0.95) * edge_fade_top * edge_fade_bot;

	ALBEDO = color;
	ROUGHNESS = 0.28;
	SPECULAR = 0.45;
	EMISSION = color * emission_strength;
	ALPHA = alpha;
}
