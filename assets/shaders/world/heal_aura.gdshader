shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_mix, shadows_disabled;

// Hào quang hồi máu quanh Bãi Gai: màn sáng thấp + quầng dưới đất. Mesh do HealAura dựng, không dùng ảnh.
// COLOR.r = 1: màn sáng (UV.y = 0 ở chân, 1 ở đỉnh). COLOR.g = 1: đường viền. Còn lại: quầng đất (UV.y = độ xa viền).

uniform vec4 base_color : source_color = vec4(0.647, 0.969, 0.706, 1.0);
uniform vec4 wall_color : source_color = vec4(0.373, 0.878, 0.541, 1.0);
uniform vec4 glow_color : source_color = vec4(0.424, 0.941, 0.580, 1.0);
// 0 = tắt. HealAura tăng khi có người đứng trong bãi.
uniform float power : hint_range(0.0, 2.0) = 0.0;
// Màn sáng phía trước mờ hơn phía sau để không che nhân vật.
uniform float front_dim : hint_range(0.0, 1.0) = 0.62;

// Làm tối toàn cảnh (ulti, cutscene), như các sprite khác.
global uniform float world_dim;

void vertex() {
	VERTEX.y *= 1.0 + COLOR.r * 0.09 * sin(UV.x * 18.85 + TIME * 0.8);
}

void fragment() {
	// Độ sáng chia nấc cho hợp pixel art
	float a;
	vec3 col;
	if (COLOR.r > 0.5) {
		float s = floor(min(UV.y, 0.999) * 6.0);
		a = s < 1.0 ? 0.62 : s < 2.0 ? 0.50 : s < 3.0 ? 0.38 : s < 4.0 ? 0.26 : s < 5.0 ? 0.16 : 0.08;
		a *= FRONT_FACING ? front_dim : 1.0;
		col = s < 1.0 ? base_color.rgb : wall_color.rgb;
	} else if (COLOR.g > 0.5) {
		a = 0.8;
		col = base_color.rgb;
	} else {
		float s = floor(min(UV.y, 0.999) * 5.0);
		a = (0.36 - 0.065 * s) * (1.0 - UV.y * 0.3);
		col = glow_color.rgb;
	}
	ALBEDO = col * (1.0 - world_dim);
	ALPHA = clamp(a * power * (1.0 + 0.08 * sin(TIME * 2.6)), 0.0, 1.0);
}
