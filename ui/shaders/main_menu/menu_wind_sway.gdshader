shader_type canvas_item;

// Gió nhẹ cho nền Main Menu: lớp ảnh lắc lư theo sóng, gốc (đáy ảnh) đứng yên, ngọn (phía trên) lay mạnh hơn.
// Kèm làm mờ tuỳ chọn (9 mẫu) để nền luôn nhoè, không giành sự chú ý của chữ.

uniform float strength = 4.0;          // biên độ lắc (pixel ảnh gốc)
uniform float speed = 0.8;             // tốc độ gió
uniform float wave_scale = 3.0;        // độ dày của các dải sóng
uniform float anchor_power = 1.4;      // >1: càng lên cao càng lắc mạnh
uniform float gust_strength = 0.6;     // cường độ cơn gió giật
uniform float blur_radius = 0.0;       // làm mờ thêm (pixel ảnh gốc), 0 = tắt
uniform vec4 tint : source_color = vec4(1.0);

void fragment() {
	vec2 uv = UV;
	float t = TIME * speed;
	float w = pow(clamp(1.0 - uv.y, 0.0, 1.0), anchor_power);
	float n = sin(uv.y * wave_scale * 6.2831 + t * 2.0 + sin(uv.x * 4.0 + t) * 1.5) * 0.6
		+ sin(uv.x * wave_scale * 9.0 - t * 1.3 + uv.y * 3.0) * 0.4;
	float gust = 1.0 + gust_strength * (sin(t * 0.37) * sin(t * 0.23 + 1.0));
	vec2 off = vec2(n, n * 0.22) * strength * gust * w * TEXTURE_PIXEL_SIZE;
	vec2 p = uv + off;
	vec4 c = texture(TEXTURE, p);
	if (blur_radius > 0.01) {
		vec2 r = TEXTURE_PIXEL_SIZE * blur_radius;
		c = c * 0.2
			+ (texture(TEXTURE, p + vec2(r.x, 0.0)) + texture(TEXTURE, p - vec2(r.x, 0.0))
			+ texture(TEXTURE, p + vec2(0.0, r.y)) + texture(TEXTURE, p - vec2(0.0, r.y))
			+ texture(TEXTURE, p + r * 0.7) + texture(TEXTURE, p - r * 0.7)
			+ texture(TEXTURE, p + vec2(r.x, -r.y) * 0.7) + texture(TEXTURE, p + vec2(-r.x, r.y) * 0.7)) * 0.1;
	}
	COLOR = c * tint;
}
