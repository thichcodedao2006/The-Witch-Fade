shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never;

// Luồng sáng vàng mật ong dịu nhẹ chiếu từ trên xuống, không gây chói hay che nhân vật.
uniform vec3 core_color : source_color = vec3(1.0, 0.86, 0.42);
uniform vec3 outer_color : source_color = vec3(0.95, 0.62, 0.14);
uniform float intensity : hint_range(0.0, 2.0) = 0.78;
uniform float alpha : hint_range(0.0, 1.0) = 1.0;
uniform float drop_progress : hint_range(0.0, 1.0) = 1.0;

void fragment() {
	float y = UV.y; // 0 = trên cao, 1 = sát đất
	float drop_mask = smoothstep(drop_progress + 0.15, drop_progress - 0.22, y);

	// Mờ mềm ở đỉnh cao và dịu xuống ở chân
	float v_fade = smoothstep(0.0, 0.42, y) * smoothstep(1.0, 0.82, y);

	// Các vệt sáng mềm rất nhẹ trôi xuống
	float ang = UV.x * TAU;
	float rays = 0.65 + 0.35 * sin(ang * 5.0 + TIME * 1.8) * cos(ang * 2.0 - TIME * 1.1);

	// Mờ dần mượt ra 2 mép trụ
	float fresnel = pow(abs(dot(normalize(NORMAL), normalize(VIEW))), 1.7);

	float a = drop_mask * v_fade * fresnel * rays * alpha * 0.42;
	vec3 col = mix(outer_color, core_color, clamp(fresnel * 1.1, 0.0, 1.0));
	ALBEDO = col * intensity;
	ALPHA = clamp(a, 0.0, 0.55);
}
