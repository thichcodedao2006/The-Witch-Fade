shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

// Tấm làm tối cảnh vật phía sau bếp lúc nướng, để con cá nổi lên. Mờ dần ở mép dưới
// nên không thấy đường cắt với mặt đất.

uniform vec3 tint : source_color = vec3(0.16, 0.08, 0.07);
uniform float amount : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	ALBEDO = tint;
	ALPHA = amount * (1.0 - smoothstep(0.62, 1.0, UV.y));
}
