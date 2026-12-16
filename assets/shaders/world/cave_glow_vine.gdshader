shader_type spatial;
render_mode cull_back;

// Dây leo / nấm / tinh thể phát sáng trong hang Người giữ lễ (cảm hứng từ dây leo xanh ngọc trên mình Mộc Hươu).
// COLOR.rgb = màu phát sáng của từng phần (thân nấm tối → gần như không sáng); COLOR.a = pha nhịp sáng (0..1).

uniform float emission_energy : hint_range(0.0, 8.0, 0.05) = 2.2;
uniform float pulse_speed : hint_range(0.0, 6.0, 0.05) = 1.3;
uniform float pulse_depth : hint_range(0.0, 1.0, 0.05) = 0.45;
uniform float albedo_mix : hint_range(0.0, 1.0, 0.05) = 0.35;

void fragment() {
	float pulse = 1.0 - pulse_depth * (0.5 + 0.5 * sin(TIME * pulse_speed + COLOR.a * TAU));
	ALBEDO = COLOR.rgb * albedo_mix;
	EMISSION = COLOR.rgb * emission_energy * pulse;
	ROUGHNESS = 0.6;
}
