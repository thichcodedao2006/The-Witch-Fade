shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never;

// Quầng sáng bùng nổ vàng ấm dịu phía sau nhân vật (làm nổi bật nhân vật thay vì che lấp).
uniform vec3 core_color : source_color = vec3(1.0, 0.92, 0.60);
uniform vec3 glow_color : source_color = vec3(0.98, 0.70, 0.18);
uniform float alpha : hint_range(0.0, 1.0) = 1.0;

void vertex() {
	vec3 sx = vec3(length(MODEL_MATRIX[0].xyz), 0.0, 0.0);
	vec3 sy = vec3(0.0, length(MODEL_MATRIX[1].xyz), 0.0);
	vec3 sz = vec3(0.0, 0.0, length(MODEL_MATRIX[2].xyz));
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(
		INV_VIEW_MATRIX[0] * sx.x,
		INV_VIEW_MATRIX[1] * sy.y,
		INV_VIEW_MATRIX[2] * sz.z,
		MODEL_MATRIX[3]
	);
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);

	float soft_core = exp(-r * r * 4.2) * 0.55;
	float outer_halo = exp(-r * r * 1.8) * 0.42;

	float a = (soft_core + outer_halo) * smoothstep(1.0, 0.65, r) * alpha * 0.68;
	vec3 col = mix(glow_color, core_color, clamp(soft_core * 1.4, 0.0, 1.0));
	ALBEDO = col * 0.92;
	ALPHA = clamp(a, 0.0, 0.62);
}
