shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never;

// Quầng sáng vàng ấm + vòng năng lượng mờ mềm lan rộng dưới chân nhân vật (không gắt trắng).
uniform vec3 glow_color : source_color = vec3(0.98, 0.74, 0.22);
uniform vec3 ring_color : source_color = vec3(1.0, 0.90, 0.52);
uniform float progress : hint_range(0.0, 1.0) = 0.0;
uniform float alpha : hint_range(0.0, 1.0) = 1.0;

void fragment() {
	vec2 centered = UV * 2.0 - 1.0;
	float r = length(centered);
	float ang = atan(centered.y, centered.x);

	// Quầng sáng vàng ấm tỏa mềm dưới chân nhân vật
	float soft_aura = exp(-r * r * 3.6) * (0.85 - 0.35 * progress) * 0.68;

	// Vòng sóng năng lượng mảnh & mềm lan rộng từ tâm ra ngoài
	float radius = mix(0.20, 0.92, progress);
	float thickness = mix(0.16, 0.085, progress);
	float outer_ring = exp(-pow((r - radius) / thickness, 2.0)) * 0.48;

	// Hào quang mảnh nhẹ phía trong (gợi hình vòng phép dịu mắt)
	float inner_r = mix(0.15, 0.68, progress);
	float subtle_hex = 0.85 + 0.15 * cos(ang * 6.0 + TIME * 1.6);
	float inner_ring = exp(-pow((r - inner_r) / 0.055, 2.0)) * 0.28 * subtle_hex;

	float edge_clip = smoothstep(1.0, 0.78, r);
	float a = (soft_aura + outer_ring + inner_ring) * edge_clip * alpha;
	vec3 col = mix(glow_color, ring_color, clamp(outer_ring + inner_ring, 0.0, 1.0));

	ALBEDO = col * 0.95;
	ALPHA = clamp(a, 0.0, 0.72);
}
