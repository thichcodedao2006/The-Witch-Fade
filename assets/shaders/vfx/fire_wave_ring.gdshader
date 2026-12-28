// Vành lửa của sóng lửa (FireWave) trên mặt đất. Lưới là một dải tròn vừa đúng bề rộng vành,
// nên card đồ họa chỉ tô phần có lửa, không phủ cả màn hình.
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;

uniform float radius = 1.5;
// 0 = vừa nổ, 1 = tan hết.
uniform float progress : hint_range(0.0, 1.0) = 0.0;
uniform float time_len = 0.85;

const float WIDTH = 2.6;
// Bảng màu lửa của project (đỏ sẫm → kem), đổi sẵn sang màu tuyến tính.
const vec3 RAMP[6] = {
	vec3(0.1946, 0.0091, 0.0060), vec3(0.5149, 0.0252, 0.0080), vec3(0.8388, 0.1221, 0.0116),
	vec3(0.9560, 0.3515, 0.0252), vec3(1.0, 0.7011, 0.1170), vec3(1.0, 0.9216, 0.6172)
};

varying vec2 flat_pos;

float hash(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x),
		mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

void vertex() {
	// VERTEX trong lưới là hướng đơn vị; UV.y = 0 mép trong, 1 mép ngoài.
	VERTEX.xz *= mix(max(radius - WIDTH - 0.8, 0.0), radius + 0.8, UV.y);
	flat_pos = VERTEX.xz;
}

void fragment() {
	vec2 p = floor(flat_pos * 32.0) / 32.0;      // cùng cỡ điểm ảnh với sprite (32 px / m)
	float d = max(length(p), 0.001);
	float n = noise(p * 2.4 - p / d * progress * time_len * 14.0 + 99.0);
	float k = radius - d + (n - 0.5) * 1.5;
	if (k < 0.0 || k > WIDTH) {
		discard;
	}
	float v = (k < 0.35 ? 0.75 + k : 1.12 - k / WIDTH) * (1.0 - progress * progress * 0.75) + (n - 0.5) * 0.35;
	if (v < 0.2) {
		discard;
	}
	ALBEDO = RAMP[min(int((v - 0.2) * 7.0), 5)];
}
