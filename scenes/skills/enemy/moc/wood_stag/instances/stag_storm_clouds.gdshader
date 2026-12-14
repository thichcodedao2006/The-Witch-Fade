shader_type canvas_item;

// Mây đen GĐ3 của Mộc Hươu (preview "Mộc Hươu Hắc Tinh · chuyển GĐ3"): 2 tầng mây fBm trôi khác tốc độ,
// mép trên-trái sáng hơn (ánh tím), dày ở rìa màn hình, chừa khoảng hở quanh boss. Sét lóe sáng mây từ trong.
// Vẽ trên CanvasLayer phủ toàn màn hình (StagStormSky), dưới HUD.

uniform float density : hint_range(0.0, 1.0) = 0.0;
uniform float flash : hint_range(0.0, 1.0) = 0.0;
/// Tâm khoảng hở (UV màn hình) và bán kính theo bề ngang màn hình khi mây dày nhất.
uniform vec2 gap_center = vec2(0.5, 0.5);
uniform float gap_radius = 0.42;
/// Độ mờ còn lại giữa khoảng hở.
uniform float gap_alpha = 0.06;
uniform float aspect = 1.777;
/// Số ô noise theo chiều cao màn hình (to = mây nhỏ).
uniform float cloud_scale = 1.9;
/// Dời theo camera (ô noise) để mây bám thế giới.
uniform vec2 offset = vec2(0.0);
uniform vec2 wind_a = vec2(-0.035, -0.02);
uniform vec2 wind_b = vec2(-0.07, -0.024);

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float vnoise(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), u.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), u.x), u.y);
}
float fbm(vec2 p) {
	float a = 0.5, s = 0.0, n = 0.0;
	for (int i = 0; i < 6; i++) { s += a * vnoise(p); n += a; p = p * 2.03 + vec2(17.3, 9.1); a *= 0.52; }
	return s / n;
}

void fragment() {
	vec2 p = vec2(UV.x * aspect, UV.y) * cloud_scale + offset;
	vec2 pa = p + wind_a * TIME;
	float na = fbm(pa);
	float nl = fbm(pa - vec2(0.03));
	float lit = clamp(0.5 + (na - nl) * 6.0, 0.0, 1.0);
	float k = smoothstep(0.5, 0.8, na);
	float aa = smoothstep(0.5, 0.66, na) * 0.94 + smoothstep(0.42, 0.52, na) * 0.1;
	vec3 ca = vec3(30.0 + 38.0 * lit - 16.0 * k, 22.0 + 26.0 * lit - 12.0 * k, 44.0 + 52.0 * lit - 18.0 * k) / 255.0;
	vec2 pb = p * 1.45 + vec2(5.2, 1.3) + wind_b * TIME;
	float nb = fbm(pb);
	float lb = clamp(0.5 + (nb - fbm(pb - vec2(0.03))) * 6.0, 0.0, 1.0);
	float ab = smoothstep(0.52, 0.7, nb) * 0.6;
	vec3 cb = vec3(40.0 + 40.0 * lb, 30.0 + 28.0 * lb, 58.0 + 50.0 * lb) / 255.0;
	vec3 col = mix(cb, ca, aa);
	float a = aa + ab * (1.0 - aa);
	// sét lóe sáng mây từ bên trong
	float fl = flash * smoothstep(0.5, 0.66, na) * (0.35 + 0.65 * lit);
	col += vec3(225.0, 190.0, 255.0) / 255.0 * fl;
	// khoảng hở quanh boss, thu hẹp khi mây dày
	float r0 = mix(1.1, gap_radius, density);
	float d = length(vec2(UV.x - gap_center.x, (UV.y - gap_center.y) / aspect));
	float m = mix(gap_alpha + 0.1 * flash, 1.0, smoothstep(r0 * 0.3, r0, d));
	COLOR = vec4(col, clamp(a, 0.0, 1.0) * m * density * 0.95);
}
