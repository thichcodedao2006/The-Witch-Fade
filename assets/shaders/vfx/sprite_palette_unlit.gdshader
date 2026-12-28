// VFX dùng sheet 8-bit + bảng màu (tools/sprite_palette), không nhận sáng và KHÔNG billboard:
// giữ hướng xoay của node (vd. luồng lửa xoay bằng Orient.face_along_ground).
shader_type spatial;
render_mode unshaded, cull_disabled;

// Ảnh xám 8-bit chứa số thứ tự màu (không phải màu).
uniform sampler2D sprite_texture : filter_nearest;
// 256 ô × số hàng, ô 0 trong suốt. Mỗi hàng là một bộ màu.
uniform sampler2D palette : source_color, filter_nearest;
uniform int palette_row = 0;

void fragment() {
	vec4 tex = texelFetch(palette, ivec2(int(texture(sprite_texture, UV).r * 255.0 + 0.5), palette_row), 0);
	ALBEDO = tex.rgb * COLOR.rgb;
	ALPHA = tex.a * COLOR.a;
	ALPHA_SCISSOR_THRESHOLD = 0.5;
}
