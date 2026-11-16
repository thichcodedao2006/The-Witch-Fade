shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_mix;

// Vòng bọt loang trên mặt nước ở chân thác. Đặt trên một PlaneMesh nằm ngang,
// hơi cao hơn mặt nước. Bọt dày ở tâm, loang dần và tan ra phía ngoài.

uniform vec4 color_foam : source_color = vec4(0.976, 0.996, 1.0, 1.0);
uniform float opacity : hint_range(0.0, 1.0, 0.05) = 0.8;
uniform float flow_speed : hint_range(0.0, 2.0, 0.01) = 0.18;
uniform float inner_radius : hint_range(0.0, 1.0, 0.01) = 0.05;
uniform float outer_radius : hint_range(0.0, 1.0, 0.01) = 0.95;
uniform float softness : hint_range(0.0, 0.3, 0.01) = 0.12;
uniform sampler2D noise_texture : hint_default_white, filter_linear_mipmap, repeat_enable;

void fragment() {
	vec2 c = UV * 2.0 - 1.0;
	float r = length(c);
	float t = TIME * flow_speed;

	// Noise toạ độ cực, cuộn ra ngoài (ang * 4 lặp đúng chu kỳ nên không có đường nối)
	float ang = atan(c.y, c.x) / 6.2831 * 4.0;
	float n1 = texture(noise_texture, vec2(ang, r * 1.5 - t)).r;
	float n2 = texture(noise_texture, c * 0.8 + vec2(t * 0.2, t * 0.1)).r;
	float n = n1 * 0.6 + n2 * 0.4;

	float falloff = 1.0 - smoothstep(inner_radius, outer_radius, r);
	float foam = smoothstep(1.0 - falloff, 1.0 - falloff + softness, n);

	ALBEDO = color_foam.rgb;
	ALPHA = foam * opacity;
}
