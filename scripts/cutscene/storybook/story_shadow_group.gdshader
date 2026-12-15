// Bóng đổ mềm cho con rối (dùng trên CanvasGroup): rối như dán trên tấm màn giấy được rọi sáng từ sau.
shader_type canvas_item;
render_mode unshaded;
uniform sampler2D screen_texture : hint_screen_texture, repeat_disable, filter_linear_mipmap;
uniform vec2 offset_px = vec2(14.0, 10.0);
uniform float blur_lod = 2.5;
uniform vec4 shadow_color : source_color = vec4(0.1, 0.04, 0.0, 0.45);

void fragment() {
	vec4 c = textureLod(screen_texture, SCREEN_UV, 0.0);
	if (c.a > 0.0001) c.rgb /= c.a;
	float sh = textureLod(screen_texture, SCREEN_UV - offset_px * SCREEN_PIXEL_SIZE, blur_lod).a * shadow_color.a;
	vec4 outc;
	outc.a = c.a + sh * (1.0 - c.a);
	outc.rgb = (c.rgb * c.a + shadow_color.rgb * sh * (1.0 - c.a)) / max(outc.a, 0.0001);
	COLOR = outc;
}
