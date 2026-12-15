shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;

// Vạch báo trên đất của Mộc Hươu, vẽ bằng shader trên PlaneMesh 1×1 (scale theo kích thước thật):
// shape 0 = vòng tròn (bán kính = nửa cạnh), 1 = dải chữ nhật (UV.x dọc chiều dài), 2 = hình quạt
// (gốc ở tâm mặt phẳng, mở theo +X, nửa góc half_angle), 3 = vòng viền nét đứt không tô (vòng báo
// điểm rơi của lob() trong artifact), 4 = vòng viền liền nhấp nháy (blink) + đĩa mờ lớn dần theo progress
// (bom hạt chờ nổ, mine() trong artifact), 5 = hình quạt viền nét đứt + tô mờ fill_alpha (vùng Bào Tử Ngủ,
// sporeCone() trong artifact; rim_m = 0 thì chỉ còn phần tô). progress: phần tô đậm chạy từ tâm / gốc ra.

uniform int shape = 0;
uniform vec4 color : source_color = vec4(0.49, 0.84, 0.23, 1.0);
uniform float progress = 0.0;
uniform float half_angle = 0.6;
uniform float flash = 0.0;
uniform float alpha = 1.0;
uniform vec2 size = vec2(2.0, 2.0); // kích thước thật (m), để viền giữ bề dày theo mét
uniform float rim_m = 0.12;
// shape 3: chu kỳ một nét + khoảng trống (m) và tỉ lệ phần nét.
uniform float dash_m = 0.21;
uniform float dash_ratio = 0.555;
// shape 4: độ đậm viền (0..1) và độ đậm đĩa tô.
uniform float blink = 1.0;
uniform float fill_alpha = 0.18;

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float inside = 0.0;
	float rim = 0.0;
	float fill = 0.0;
	if (shape == 0) {
		float d = length(p);
		float rim_n = rim_m / (size.x * 0.5);
		inside = step(d, 1.0);
		rim = step(1.0 - rim_n, d) * inside;
		fill = step(d, progress) * inside;
		// vạch chạy quanh vòng
		float a = atan(p.y, p.x);
		rim *= 0.6 + 0.4 * step(0.0, sin(a * 18.0 - TIME * 6.0));
	} else if (shape == 1) {
		float rx = rim_m / size.x;
		float ry = rim_m / size.y;
		inside = 1.0;
		rim = max(step(UV.y, ry) + step(1.0 - ry, UV.y), step(UV.x, rx) + step(1.0 - rx, UV.x));
		rim = min(rim, 1.0);
		fill = step(UV.x, progress);
		// mũi tên chạy dọc dải
		float chev = fract(UV.x * size.x / max(size.y, 0.01) * 0.8 - TIME * 1.5);
		fill = max(fill, 0.35 * step(abs(chev - abs(UV.y - 0.5) * 0.8 - 0.3), 0.06));
	} else if (shape == 3) {
		float d = length(p);
		float rim_n = rim_m / (size.x * 0.5);
		float n = max(floor(PI * size.x / dash_m), 4.0);
		float t = fract(atan(p.y, p.x) / TAU * n);
		inside = step(d, 1.0) * step(1.0 - rim_n, d) * step(t, dash_ratio);
		rim = inside;
	} else if (shape == 4) {
		float d = length(p);
		float rim_n = rim_m / (size.x * 0.5);
		rim = step(1.0 - rim_n, d) * step(d, 1.0);
		fill = step(d, progress);
		inside = max(rim, fill);
	} else if (shape == 5) {
		float d = length(p);
		float ang = atan(p.y, p.x);
		float a = abs(ang);
		float R = size.x * 0.5;
		float rim_n = rim_m / R;
		inside = step(d, 1.0) * step(a, half_angle);
		float on_arc = step(1.0 - rim_n, d);
		float on_side = step(half_angle - rim_n / max(d, 0.05), a);
		// vị trí dọc chu vi (m): cạnh thẳng tính theo khoảng cách từ gốc, cung tính theo độ dài cung
		float s_len = mix(d * R, R * (ang + half_angle), on_arc);
		float dash = step(fract(s_len / dash_m), dash_ratio);
		rim = inside * max(on_arc, on_side) * dash * step(0.0001, rim_m);
		fill = inside;
	} else {
		float d = length(p);
		float a = abs(atan(p.y, p.x));
		float rim_n = rim_m / (size.x * 0.5);
		inside = step(d, 1.0) * step(a, half_angle);
		rim = inside * max(step(1.0 - rim_n, d), step(half_angle - rim_n / max(d, 0.05), a));
		fill = inside * step(d, progress);
	}
	if (inside < 0.5) discard;
	float a_out = mix(0.18, 0.55, fill);
	a_out = max(a_out, rim * 0.95);
	vec3 c = mix(color.rgb, vec3(1.0), max(flash, rim * 0.35));
	if (shape == 3) {
		c = mix(color.rgb, vec3(1.0), flash);
	}
	if (shape == 4) {
		c = color.rgb;
		a_out = max(rim * blink, fill * fill_alpha);
	}
	if (shape == 5) {
		c = color.rgb;
		a_out = max(rim * 0.9, fill * fill_alpha);
	}
	ALBEDO = c;
	ALPHA = a_out * alpha * color.a;
}
