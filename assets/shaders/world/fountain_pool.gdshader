shader_type spatial;
render_mode cull_back, diffuse_toon, specular_toon, depth_draw_never;

// Mặt nước bể đài phun nước (tối ưu cho gl_compatibility).
// Tích hợp sẵn gợn sóng đồng tâm lan ra từ chân thác + vòng bọt rỗng mềm trên cùng một mặt
// để tránh tuyệt đối lỗi depth/transparency sorting và không bao giờ cắt vào trụ giữa.
// UV: (0..1, 0..1) với tâm hình tròn tại (0.5, 0.5), mép ngoài tại r = 1.0.

group_uniforms Colors;
uniform vec4 color_center : source_color = vec4(0.14, 0.42, 0.62, 1.0);
uniform vec4 color_edge : source_color = vec4(0.28, 0.64, 0.78, 1.0);
uniform vec4 color_highlight : source_color = vec4(0.84, 0.96, 1.0, 1.0);
uniform vec4 color_foam : source_color = vec4(0.92, 0.97, 1.0, 1.0);

group_uniforms Transparency;
uniform float alpha_water : hint_range(0.0, 1.0, 0.02) = 0.72;
uniform float alpha_foam : hint_range(0.0, 1.0, 0.02) = 0.84;

group_uniforms Ripples;
uniform float ripple_speed : hint_range(0.0, 3.0, 0.05) = 0.85;
uniform float ripple_frequency : hint_range(1.0, 30.0, 0.5) = 14.0;
uniform float ripple_strength : hint_range(0.0, 1.0, 0.02) = 0.24;
uniform float wave_height : hint_range(0.0, 0.05, 0.002) = 0.008;

group_uniforms FoamRing;
// Tọa độ bán kính chuẩn hóa (0 = tâm bể, 1 = sát thành bể).
uniform float foam_center_radius : hint_range(0.0, 1.0, 0.01) = 0.64;
uniform float foam_inner_width : hint_range(0.02, 0.4, 0.01) = 0.11;
uniform float foam_outer_width : hint_range(0.02, 0.5, 0.01) = 0.20;
uniform float foam_opacity : hint_range(0.0, 1.0, 0.02) = 0.54;
uniform float foam_noise_scale : hint_range(0.5, 10.0, 0.1) = 3.2;
uniform float foam_speed : hint_range(0.0, 2.0, 0.02) = 0.26;

group_uniforms;
uniform sampler2D noise_texture : hint_default_white, filter_linear_mipmap, repeat_enable;

void vertex() {
	vec2 c = UV * 2.0 - 1.0;
	float r = length(c);
	float t = TIME * ripple_speed;
	float dist_from_impact = abs(r - foam_center_radius);
	float atten = exp(-dist_from_impact * 2.4);
	float wave = sin(r * ripple_frequency * 6.283185 - t * 6.283185) * atten;
	VERTEX.y += wave * wave_height;
}

void fragment() {
	vec2 c = UV * 2.0 - 1.0;
	float r = length(c);
	if (r > 1.0) {
		discard;
	}

	float t = TIME * foam_speed;
	float tr = TIME * ripple_speed;

	// Noise 2 lớp dùng tọa độ Cartesian xoay theo bán kính để không có đường nối (seam)
	vec2 dir = (r > 0.0001) ? (c / r) : vec2(1.0, 0.0);
	vec2 flow_uv1 = c * foam_noise_scale - dir * t * 0.65;
	vec2 flow_uv2 = c * (foam_noise_scale * 1.65) - dir * t * 1.05 + vec2(0.37, 0.61);
	float n1 = texture(noise_texture, flow_uv1).r;
	float n2 = texture(noise_texture, flow_uv2).r;
	float noise_val = n1 * 0.62 + n2 * 0.38;

	// Gợn sóng đồng tâm lan từ chân màn nước ra ngoài
	float ring_dist = r - foam_center_radius;
	float ripple_phase = ring_dist * ripple_frequency * 6.283185 - tr * 6.283185 + noise_val * 2.2;
	float ripple_wave = sin(ripple_phase);
	float ripple_env = smoothstep(foam_center_radius - 0.16, foam_center_radius, r) * (1.0 - smoothstep(0.86, 1.0, r));
	float highlight_band = smoothstep(0.55, 0.95, ripple_wave) * ripple_env * ripple_strength;

	// Gợn sóng nhỏ nhẹ trên toàn mặt nước
	float micro_n = texture(noise_texture, c * 4.5 + vec2(tr * 0.18, -tr * 0.14)).r;
	float caustic = smoothstep(0.56, 0.84, micro_n) * 0.14;

	// Chuyển màu nước từ sâu ở giữa ra trong sáng ở rìa
	vec3 water_col = mix(color_center.rgb, color_edge.rgb, smoothstep(0.25, 0.95, r));
	water_col = mix(water_col, color_highlight.rgb, clamp(highlight_band + caustic, 0.0, 0.65));

	// Vòng bọt rỗng mềm quanh chân màn nước (không phủ vào tâm trụ giữa)
	float inner_mask = smoothstep(foam_center_radius - foam_inner_width, foam_center_radius - 0.01, r);
	float outer_mask = 1.0 - smoothstep(foam_center_radius + 0.01, foam_center_radius + foam_outer_width, r);
	float ring_profile = inner_mask * outer_mask;

	// Xé lẻ rìa bọt bằng noise để tự nhiên, không đặc cứng
	float foam_breakup = smoothstep(0.28, 0.76, noise_val * 0.75 + ring_profile * 0.55);
	float foam_mask = ring_profile * foam_breakup * foam_opacity;

	// Gợn bọt mảnh rất nhẹ dọc sát thành bể
	float rim_foam = smoothstep(0.93, 0.995, r) * smoothstep(0.45, 0.80, n1) * 0.22;
	foam_mask = clamp(foam_mask + rim_foam, 0.0, 0.85);

	// Fresnel nhẹ cho cảm giác mặt nước phản chiếu bầu trời
	float fres = pow(1.0 - clamp(dot(normalize(NORMAL), VIEW), 0.0, 1.0), 3.0);
	vec3 final_col = mix(water_col, color_highlight.rgb, fres * 0.25);
	final_col = mix(final_col, color_foam.rgb, foam_mask);

	ALBEDO = final_col;
	ROUGHNESS = mix(0.18, 0.65, foam_mask);
	SPECULAR = mix(0.55, 0.15, foam_mask);
	EMISSION = final_col * 0.06;
	ALPHA = clamp(mix(alpha_water, alpha_foam, foam_mask) + fres * 0.12, 0.0, 0.96);
}
