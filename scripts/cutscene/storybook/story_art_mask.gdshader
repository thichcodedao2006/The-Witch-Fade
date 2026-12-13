// Cắt tranh minh hoạ theo hình khung (mặt nạ trắng = hiện).
shader_type canvas_item;
uniform sampler2D mask_tex : filter_linear, repeat_disable;
uniform vec4 mask_map = vec4(1.0, 1.0, 0.0, 0.0);   // uv_mask = uv * xy + zw

void fragment() {
	vec2 muv = UV * mask_map.xy + mask_map.zw;
	float m = texture(mask_tex, muv).a;
	if (muv.x < 0.0 || muv.y < 0.0 || muv.x > 1.0 || muv.y > 1.0) m = 0.0;
	COLOR.a *= m;
}
