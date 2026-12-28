// Bóng mờ của sprite 8-bit + bảng màu: như sprite_palette_unlit nhưng trong suốt theo modulate.a
// (sprite_palette_unlit cắt alpha ở 0.5 nên không vẽ được bóng nhạt).
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;

uniform sampler2D sprite_texture : filter_nearest;
uniform sampler2D palette : source_color, filter_nearest;
uniform int palette_row = 0;

void fragment() {
	vec4 tex = texelFetch(palette, ivec2(int(texture(sprite_texture, UV).r * 255.0 + 0.5), palette_row), 0);
	ALBEDO = tex.rgb * COLOR.rgb;
	ALPHA = tex.a * COLOR.a;
}
