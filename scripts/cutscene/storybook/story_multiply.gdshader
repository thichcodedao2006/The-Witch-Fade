// Lớp hạt giấy: nhân màu nền với ảnh, đậm nhạt theo amount.
shader_type canvas_item;
render_mode blend_mul;
uniform float amount = 0.35;
void fragment() {
	vec4 t = texture(TEXTURE, UV);
	COLOR = vec4(mix(vec3(1.0), t.rgb, amount * t.a), 1.0);
}
