shader_type spatial;
render_mode cull_disabled, diffuse_toon, specular_toon;

// Thác nước stylized toon (mượt, đục) cho The Witch Fade.
// UV: x = ngang (0 trái -> 1 phải), y = dọc (0 đỉnh thác -> 1 chân thác).
//   - Thân nước: 2 lớp noise cuộn chậm, chuyển màu mượt từ đỉnh (sáng) xuống thân (sâu)
//   - Vệt bọt mảnh chảy dọc (streaks), mềm mép
//   - Bọt dày ở đỉnh thác, chân thác và hai mép; bị noise xé lẻ cho tự nhiên
//   - Viền sáng fresnel + gợn sóng nhẹ ở vertex để dòng nước có khối

group_uniforms Colors;
uniform vec4 color_top : source_color = vec4(0.56, 0.79, 0.94, 1.0);
uniform vec4 color_mid : source_color = vec4(0.333, 0.537, 0.827, 1.0);
uniform vec4 color_deep : source_color = vec4(0.17, 0.36, 0.66, 1.0);
uniform vec4 color_foam : source_color = vec4(0.976, 0.996, 1.0, 1.0);
uniform vec4 color_rim : source_color = vec4(0.80, 0.93, 1.0, 1.0);

group_uniforms Flow;
uniform float flow_speed : hint_range(0.0, 3.0, 0.01) = 0.35;
uniform float distortion_strength : hint_range(0.0, 0.2, 0.005) = 0.035;
uniform vec2 body_scale = vec2(1.2, 0.45);
uniform float body_contrast : hint_range(0.0, 1.0, 0.05) = 0.85;

group_uniforms Streaks;
uniform vec2 streak_scale = vec2(3.0, 0.22);
uniform float streak_threshold : hint_range(0.0, 1.0, 0.01) = 0.64;
uniform float streak_softness : hint_range(0.0, 0.3, 0.01) = 0.1;
uniform float streak_opacity : hint_range(0.0, 1.0, 0.05) = 0.7;

group_uniforms Foam;
uniform float top_foam_size : hint_range(0.0, 0.5, 0.01) = 0.12;
uniform float bottom_foam_size : hint_range(0.0, 0.5, 0.01) = 0.16;
uniform float side_foam_size : hint_range(0.0, 0.3, 0.01) = 0.035;
uniform float foam_softness : hint_range(0.0, 0.3, 0.01) = 0.08;

group_uniforms Shading;
uniform float rim_strength : hint_range(0.0, 1.0, 0.05) = 0.2;
uniform float rim_power : hint_range(0.5, 8.0, 0.1) = 3.0;
uniform float emission_strength : hint_range(0.0, 1.0, 0.05) = 0.08;

group_uniforms Waves;
uniform float wave_height : hint_range(0.0, 0.5, 0.01) = 0.035;
uniform float wave_frequency : hint_range(0.0, 20.0, 0.1) = 5.0;

group_uniforms;
uniform sampler2D noise_texture : hint_default_white, filter_linear_mipmap, repeat_enable;

void vertex() {
	float t = TIME * flow_speed;
	float w = sin((UV.y * wave_frequency - t * 1.5) * 6.2831 + UV.x * 3.0);
	float n = textureLod(noise_texture, vec2(UV.x * 1.5, UV.y * 0.8 - t), 0.0).r;
	VERTEX += NORMAL * (w * 0.5 + (n - 0.5)) * wave_height;
}

void fragment() {
	float t = TIME * flow_speed;

	// Méo UV nhẹ để các lớp không trượt thẳng như băng chuyền
	float dx = texture(noise_texture, UV * vec2(2.0, 1.0) + vec2(0.0, -t * 0.7)).r;
	float dy = texture(noise_texture, UV * vec2(2.0, 1.0) + vec2(0.41, -t * 0.7 + 0.27)).r;
	vec2 uv = UV + (vec2(dx, dy) - 0.5) * 2.0 * distortion_strength;

	// Thân nước: gradient dọc + biến thiên độ sâu bằng noise
	float b1 = texture(noise_texture, uv * body_scale + vec2(0.0, -t)).r;
	float b2 = texture(noise_texture, uv * body_scale * 1.7 + vec2(0.37, -t * 1.4)).r;
	float body = (b1 + b2) * 0.5;
	vec3 base = mix(color_top.rgb, color_mid.rgb, smoothstep(0.0, 0.35, UV.y));
	base = mix(base, color_deep.rgb, smoothstep(0.42, 0.72, body) * body_contrast);

	// Vệt bọt mảnh chảy dọc
	float s1 = texture(noise_texture, uv * streak_scale + vec2(0.0, -t * 1.6)).r;
	float s2 = texture(noise_texture, uv * streak_scale * vec2(1.3, 1.1) + vec2(0.53, -t * 2.1)).r;
	float s = s1 * 0.6 + s2 * 0.4;
	float streak = smoothstep(streak_threshold, streak_threshold + streak_softness, s) * streak_opacity;

	// Bọt dày ở đỉnh / chân / mép, xé lẻ bằng noise
	float fn = texture(noise_texture, uv * vec2(3.0, 1.5) + vec2(0.0, -t * 1.2)).r;
	float top = 1.0 - smoothstep(0.0, top_foam_size, UV.y);
	float bottom = smoothstep(1.0 - bottom_foam_size, 1.0, UV.y);
	float side = (1.0 - smoothstep(0.0, side_foam_size, min(UV.x, 1.0 - UV.x))) * 0.8;
	float mask = max(max(top, bottom), side);
	float foam = smoothstep(1.0 - mask, 1.0 - mask + foam_softness, fn);

	vec3 color = mix(base, color_foam.rgb, max(foam, streak));

	// Viền sáng fresnel (dùng abs để mặt sau cũng đúng vì cull_disabled)
	float fres = pow(1.0 - clamp(abs(dot(normalize(NORMAL), VIEW)), 0.0, 1.0), rim_power);
	color = mix(color, color_rim.rgb, fres * rim_strength);

	ALBEDO = color;
	ROUGHNESS = 0.45;
	SPECULAR = 0.3;
	EMISSION = color * emission_strength;
}
