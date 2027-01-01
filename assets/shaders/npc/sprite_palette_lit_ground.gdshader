// Bản của sprite_palette_lit.gdshader cho sprite có phần nằm THẤP hơn gốc node trên màn hình (xe hàng: bánh xe, gỗ đổ
// phía trước). Billboard ngả theo camera nên phần đó chìm dưới mặt đất: bị đất che, và bị đất đổ bóng tối thui.
// Cách làm: kéo cả tấm về phía camera cho nổi khỏi mặt đất (hình trên màn hình không đổi) để nhận nắng đúng, rồi trả
// độ sâu thật cho từng điểm ảnh; phần dưới gốc lấy độ sâu mặt đất ngay chỗ nó hiện ra, nên người đứng trước / sau vẫn
// che nhau đúng.
// Sửa ánh sáng / bảng màu thì sửa cả hai file.
shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_disabled, diffuse_burley, specular_schlick_ggx;

// Ảnh xám 8-bit chứa số thứ tự màu (không phải màu).
uniform sampler2D sprite_texture : filter_nearest;
// 256 ô × số hàng, ô 0 trong suốt. Mỗi hàng là một bộ màu.
uniform sampler2D palette : source_color, filter_nearest;
uniform int palette_row = 0;
// Nâng khỏi mặt đất chừng này mét khi so độ sâu, để không nhấp nháy với đất và cỏ thấp.
uniform float ground_lift : hint_range(0.0, 0.5) = 0.08;

// Kéo tấm về phía camera chừng này mét. Phải lớn hơn khoảng 1,73 × phần thấp hơn gốc (camera nghiêng 30°).
uniform float camera_pull : hint_range(0.0, 8.0) = 3.6;

varying float ground_y;
varying float pull_scale;

vec3 srgb_to_linear(vec3 c) {
	return mix(pow((c + vec3(0.055)) * (1.0 / 1.055), vec3(2.4)), c * (1.0 / 12.92), lessThan(c, vec3(0.04045)));
}

void vertex() {
	// Sprite3D ghi modulate vào màu đỉnh ở hệ sRGB.
	if (!OUTPUT_IS_SRGB) {
		COLOR.rgb = srgb_to_linear(COLOR.rgb);
	}
	ground_y = MODEL_MATRIX[3].y + ground_lift;
	// Quay mặt về camera chính (kể cả lúc vẽ bóng đổ, nên không dùng INV_VIEW_MATRIX), giữ scale của node.
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(
		MAIN_CAM_INV_VIEW_MATRIX[0], MAIN_CAM_INV_VIEW_MATRIX[1], MAIN_CAM_INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
	MODELVIEW_MATRIX = MODELVIEW_MATRIX * mat4(
		vec4(length(MODEL_MATRIX[0].xyz), 0.0, 0.0, 0.0),
		vec4(0.0, length(MODEL_MATRIX[1].xyz), 0.0, 0.0),
		vec4(0.0, 0.0, length(MODEL_MATRIX[2].xyz), 0.0),
		vec4(0.0, 0.0, 0.0, 1.0));
	MODELVIEW_NORMAL_MATRIX = mat3(MODELVIEW_MATRIX);
	// Thu tấm về phía mắt nhìn: x/z, y/z giữ nguyên nên hình chiếu y hệt. Bỏ qua lúc vẽ bóng đổ (trực giao).
	pull_scale = 1.0;
	if (PROJECTION_MATRIX[3][3] < 0.5) {
		pull_scale = max(1.0 - camera_pull / length(MODELVIEW_MATRIX[3].xyz), 0.2);
		MODELVIEW_MATRIX = mat4(
			vec4(pull_scale, 0.0, 0.0, 0.0),
			vec4(0.0, pull_scale, 0.0, 0.0),
			vec4(0.0, 0.0, pull_scale, 0.0),
			vec4(0.0, 0.0, 0.0, 1.0)) * MODELVIEW_MATRIX;
	}
}

void fragment() {
	vec4 tex = texelFetch(palette, ivec2(int(texture(sprite_texture, UV).r * 255.0 + 0.5), palette_row), 0);
	ALBEDO = tex.rgb * COLOR.rgb;
	METALLIC = 0.0;
	ROUGHNESS = 1.0;
	SPECULAR = 0.5;
	ALPHA = tex.a * COLOR.a;
	ALPHA_SCISSOR_THRESHOLD = 0.5;

	DEPTH = FRAGCOORD.z;
	if (PROJECTION_MATRIX[3][3] < 0.5) {
		vec3 cam = INV_VIEW_MATRIX[3].xyz;
		vec3 pos = (INV_VIEW_MATRIX * vec4(VERTEX / pull_scale, 1.0)).xyz;
		if (pos.y < ground_y && cam.y > ground_y) {
			pos = mix(pos, cam, (ground_y - pos.y) / (cam.y - pos.y));      // trượt dọc tia nhìn tới mặt đất
		}
		vec4 clip = PROJECTION_MATRIX * VIEW_MATRIX * vec4(pos, 1.0);
		float ndc_z = clip.z / clip.w;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
		DEPTH = ndc_z * 0.5 + 0.5;
#else
		DEPTH = ndc_z;
#endif
	}
}
