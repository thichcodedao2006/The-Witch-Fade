// Sprite dùng sheet 8-bit + bảng màu (tools/sprite_palette), không nhận sáng, mờ dần được theo modulate.a.
// Làm giống vật liệu mặc định của Sprite3D với shaded = false, billboard = Enabled, alpha_cut = Disabled
// (vd. ong xung trận: đứng chờ thì mờ 0,55, chết thì mờ dần). Sprite không cần mờ thì dùng sprite_palette_lit
// hoặc hit_flash_palette: chúng cắt alpha nên vẽ nhẹ hơn.
shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_disabled, unshaded;

// Ảnh xám 8-bit chứa số thứ tự màu (không phải màu).
uniform sampler2D sprite_texture : filter_nearest;
// 256 ô × số hàng, ô 0 trong suốt. Mỗi hàng là một bộ màu.
uniform sampler2D palette : source_color, filter_nearest;
uniform int palette_row = 0;

vec3 srgb_to_linear(vec3 c) {
	return mix(pow((c + vec3(0.055)) * (1.0 / 1.055), vec3(2.4)), c * (1.0 / 12.92), lessThan(c, vec3(0.04045)));
}

void vertex() {
	// Sprite3D ghi modulate vào màu đỉnh ở hệ sRGB.
	if (!OUTPUT_IS_SRGB) {
		COLOR.rgb = srgb_to_linear(COLOR.rgb);
	}
	// Quay mặt về camera chính (kể cả lúc vẽ bóng đổ, nên không dùng INV_VIEW_MATRIX), giữ scale của node.
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(
		MAIN_CAM_INV_VIEW_MATRIX[0], MAIN_CAM_INV_VIEW_MATRIX[1], MAIN_CAM_INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
	MODELVIEW_MATRIX = MODELVIEW_MATRIX * mat4(
		vec4(length(MODEL_MATRIX[0].xyz), 0.0, 0.0, 0.0),
		vec4(0.0, length(MODEL_MATRIX[1].xyz), 0.0, 0.0),
		vec4(0.0, 0.0, length(MODEL_MATRIX[2].xyz), 0.0),
		vec4(0.0, 0.0, 0.0, 1.0));
	MODELVIEW_NORMAL_MATRIX = mat3(MODELVIEW_MATRIX);
}

void fragment() {
	vec4 tex = texelFetch(palette, ivec2(int(texture(sprite_texture, UV).r * 255.0 + 0.5), palette_row), 0);
	ALBEDO = tex.rgb * COLOR.rgb;
	ALPHA = tex.a * COLOR.a;
}
