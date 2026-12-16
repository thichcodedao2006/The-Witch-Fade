shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;

// Cột sáng giếng trời mềm (Khoang 3): sáng ở lõi, mờ dần ở mép hình nón và ở hai đầu.

uniform vec4 beam_color : source_color = vec4(0.45, 0.95, 0.78, 1.0);
uniform float intensity : hint_range(0.0, 1.0, 0.01) = 0.16;
uniform float edge_power : hint_range(0.5, 6.0, 0.1) = 2.2;

void fragment() {
	float facing = abs(dot(normalize(NORMAL), normalize(VIEW)));
	float core = pow(facing, edge_power);
	float ends = smoothstep(0.0, 0.3, UV.y) * (1.0 - smoothstep(0.7, 1.0, UV.y));
	ALBEDO = beam_color.rgb * intensity * core * ends;
}
