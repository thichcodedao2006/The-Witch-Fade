// Dải sương trôi ngang lặp vô tận (TextureRect cần texture_repeat = Enabled).
shader_type canvas_item;

uniform float speed = 0.012;     // vòng/giây theo UV
uniform float bob = 0.004;       // nhấp nhô dọc rất nhẹ
uniform float opacity : hint_range(0.0, 1.0) = 0.6;

void fragment() {
	vec2 uv = UV;
	uv.x += TIME * speed;
	uv.y += sin(TIME * 0.4 + UV.x * 6.2831) * bob;
	vec4 c = texture(TEXTURE, uv);
	COLOR = vec4(c.rgb, c.a * opacity);
}
