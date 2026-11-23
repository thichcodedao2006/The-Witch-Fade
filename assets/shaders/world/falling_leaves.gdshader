shader_type spatial;
render_mode cull_disabled, diffuse_toon, specular_toon;

// Shader trang trí lá rơi 3D theo khu vực cho The Witch Fade (GL Compatibility).
// Hỗ trợ cắt tự động các mẫu lá đơn từ atlas assets/nature_pack/Leaves.png,
// tự điều chỉnh tỉ lệ khung lá (aspect ratio) và xoay lật / uốn gió 3D ở vertex.
//
// zone_palette:
//   0 = Khu vực tươi tốt (Lush Green: các mẫu lá xanh tươi)
//   1 = Khu vực khô hạn (Dry / Autumn: các mẫu lá cam, đỏ, vàng úa)
//   2 = Hỗn hợp (Mixed: kết hợp cả 2 nhóm lá)

group_uniforms Atlas_And_Zone;
uniform sampler2D leaf_atlas : source_color, filter_linear_mipmap, repeat_disable;
uniform int zone_palette : hint_range(0, 2, 1) = 0;
uniform float leaf_size_scale : hint_range(0.2, 3.0, 0.05) = 1.0;
uniform float alpha_cutoff : hint_range(0.05, 0.95, 0.05) = 0.35;

group_uniforms Color_Variation;
uniform vec4 color_tint_a : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform vec4 color_tint_b : source_color = vec4(0.86, 0.98, 0.76, 1.0);
uniform float tint_strength : hint_range(0.0, 1.0, 0.05) = 0.35;
uniform float brightness_variation : hint_range(0.0, 0.5, 0.02) = 0.14;

group_uniforms Wind_And_Tumble;
uniform float tumble_speed : hint_range(0.0, 8.0, 0.1) = 2.2;
uniform float sway_amplitude : hint_range(0.0, 1.5, 0.05) = 0.28;
uniform float sway_frequency : hint_range(0.0, 6.0, 0.1) = 1.8;
uniform float flutter_bend : hint_range(0.0, 0.6, 0.02) = 0.16;
uniform vec2 wind_direction = vec2(1.0, 0.35);

group_uniforms Stylized_Shading;
uniform vec4 rim_color : source_color = vec4(1.0, 0.95, 0.78, 1.0);
uniform float rim_strength : hint_range(0.0, 1.0, 0.05) = 0.25;
uniform float rim_power : hint_range(0.5, 8.0, 0.1) = 2.5;
uniform float backlight_transmission : hint_range(0.0, 1.0, 0.05) = 0.2;

varying vec2 v_atlas_uv;
varying float v_rand_color;
varying float v_rand_bright;
varying float v_life_alpha;

float hash11(float p) {
	p = fract(p * 0.1031);
	p *= p + 33.33;
	p *= p + p;
	return fract(p);
}

// Tọa độ UV (u_min, v_min, u_width, v_height) đo từ Leaves.png (2048x2048)
vec4 get_leaf_rect(int idx) {
	if (idx == 0) {
		// Lá xanh thon dài (Top-Left 1)
		return vec4(0.0488, 0.0430, 0.1367, 0.4238);
	} else if (idx == 1) {
		// Lá xanh bầu tròn (Top-Right)
		return vec4(0.7812, 0.0410, 0.1836, 0.2285);
	} else if (idx == 2) {
		// Lá xanh hình tim (Mid-Right)
		return vec4(0.7695, 0.3105, 0.1953, 0.2539);
	} else if (idx == 3) {
		// Cỏ 3 lá xanh (Bottom-Mid)
		return vec4(0.6113, 0.5791, 0.1367, 0.1367);
	} else if (idx == 4) {
		// Lá xanh chớm úa cam ở chóp (Top-Left 2)
		return vec4(0.2227, 0.0449, 0.1367, 0.3887);
	} else if (idx == 5) {
		// Lá đỏ cam khô dài (Top-Mid-Right)
		return vec4(0.5674, 0.0410, 0.1426, 0.4863);
	} else {
		// Lá cam khô có gân rõ (Bottom-Right 1)
		return vec4(0.7852, 0.6924, 0.0957, 0.2891);
	}
}

int pick_leaf_index(float r, int palette) {
	int slot = int(floor(clamp(r, 0.0, 0.9999) * 4.0));
	if (palette == 0) {
		// Tươi tốt: 0 (xanh dài), 1 (xanh tròn), 2 (xanh tim), 3 (cỏ 3 lá)
		return slot;
	} else if (palette == 1) {
		// Khô hạn: ưu tiên lá cam gân (6), lá đỏ cam (5), lá chớm úa (4)
		if (slot == 0) return 6;
		if (slot == 1) return 5;
		if (slot == 2) return 4;
		return 6;
	} else {
		// Hỗn hợp cả 7 mẫu lá (0..6)
		return int(floor(clamp(r, 0.0, 0.9999) * 7.0));
	}
}

mat3 rotate_3d(vec3 angles) {
	vec3 c = cos(angles);
	vec3 s = sin(angles);
	mat3 rx = mat3(
		vec3(1.0, 0.0, 0.0),
		vec3(0.0, c.x, -s.x),
		vec3(0.0, s.x, c.x)
	);
	mat3 ry = mat3(
		vec3(c.y, 0.0, s.y),
		vec3(0.0, 1.0, 0.0),
		vec3(-s.y, 0.0, c.y)
	);
	mat3 rz = mat3(
		vec3(c.z, -s.z, 0.0),
		vec3(s.z, c.z, 0.0),
		vec3(0.0, 0.0, 1.0)
	);
	return ry * rx * rz;
}

void vertex() {
	// Kết hợp INSTANCE_ID và INSTANCE_CUSTOM.z (anim_offset) để mỗi hạt có seed riêng ổn định
	float base_seed = float(INSTANCE_ID) * 0.61803398875 + INSTANCE_CUSTOM.z * 13.37;
	float r_leaf = hash11(base_seed);
	float r_col = hash11(base_seed + 7.13);
	float r_bright = hash11(base_seed + 19.41);
	float r_phase = hash11(base_seed + 37.89) * 6.2831853;

	int leaf_idx = pick_leaf_index(r_leaf, zone_palette);
	vec4 rect = get_leaf_rect(leaf_idx);

	v_atlas_uv = rect.xy + UV * rect.zw;
	v_rand_color = r_col;
	v_rand_bright = (r_bright - 0.5) * 2.0;
	v_life_alpha = COLOR.a;

	// Chuẩn hóa tỉ lệ khung hình chiếc lá để lá thon không bị bẹt ngang trên Quad vuông
	float max_dim = max(rect.z, rect.w);
	vec2 aspect = vec2(rect.z, rect.w) / max(max_dim, 0.0001);
	VERTEX.xy *= aspect * leaf_size_scale;

	// Uốn cong nhẹ mặt lá theo sóng gió (flutter)
	float t = TIME * tumble_speed + r_phase;
	float bend = sin(t * 2.1 + UV.y * 3.14159) * flutter_bend;
	VERTEX.z += bend * (UV.x - 0.5);

	// Xoay lật 3D tự nhiên (Pitch / Yaw / Roll) cho từng chiếc lá
	vec3 rot_angles = vec3(
		sin(t * 0.85) * 1.15 + r_phase,
		t * 0.65 + INSTANCE_CUSTOM.x,
		cos(t * 1.05 + r_phase) * 0.95
	);
	mat3 rot = rotate_3d(rot_angles);
	VERTEX = rot * VERTEX;
	NORMAL = normalize(rot * NORMAL);

	// Chao đảo ngang theo hướng gió (sway)
	vec2 wind_dir = length(wind_direction) > 0.001 ? normalize(wind_direction) : vec2(1.0, 0.0);
	float sway = sin(TIME * sway_frequency + r_phase) * sway_amplitude;
	float sway_cross = cos(TIME * sway_frequency * 0.73 + r_phase) * (sway_amplitude * 0.45);
	VERTEX.xz += wind_dir * sway + vec2(-wind_dir.y, wind_dir.x) * sway_cross;

	// Thu nhỏ mượt khi mới sinh và trước khi biến mất (dựa vào COLOR.a từ color_ramp)
	VERTEX *= smoothstep(0.0, 0.2, COLOR.a);
}

void fragment() {
	vec4 tex = texture(leaf_atlas, v_atlas_uv);

	// Pha màu giữa color_tint_a và color_tint_b theo từng hạt
	vec3 tint = mix(color_tint_a.rgb, color_tint_b.rgb, v_rand_color);
	vec3 tinted_leaf = mix(tex.rgb, tex.rgb * tint, tint_strength);
	tinted_leaf *= (1.0 + v_rand_bright * brightness_variation);
	tinted_leaf *= COLOR.rgb;

	// Viền sáng fresnel nhẹ để lá nổi khối dưới nắng
	float fresnel = pow(1.0 - clamp(abs(dot(normalize(NORMAL), VIEW)), 0.0, 1.0), rim_power);
	vec3 final_color = mix(tinted_leaf, rim_color.rgb, fresnel * rim_strength);

	ALBEDO = final_color;
	ROUGHNESS = 0.65;
	SPECULAR = 0.2;
	EMISSION = final_color * backlight_transmission;

	ALPHA = tex.a * v_life_alpha;
	ALPHA_SCISSOR_THRESHOLD = alpha_cutoff;
}
