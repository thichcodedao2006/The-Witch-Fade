shader_type spatial;
render_mode unshaded, cull_disabled, depth_test_disabled, depth_draw_never, blend_mix, shadows_disabled;

// Tia Thái Dương / vạch báo tia của Mộc Hươu, vẽ lại theo MHV.beam (mh_vfx.js) và g() của beam() (index.html).
// UV = toạ độ pixel artifact trong hệ trục của tia: x dọc tia (0 = miệng phát, L = điểm chạm), y ngang tia.
// beam_mode 0: vạch báo nét đứt [10,6] chạy dọc tia. beam_mode 1: tia.

uniform int beam_mode = 1;
uniform float L = 200.0;
uniform float W = 20.0;
uniform float t = 0.0;
uniform float alpha = 1.0;
uniform float line_w = 2.0;
uniform float dash_on = 10.0;
uniform float dash_period = 16.0;
uniform float dash_speed = 60.0;
uniform vec3 c_mid : source_color = vec3(0.25, 0.66, 0.23);
uniform vec3 c_main : source_color = vec3(0.49, 0.84, 0.23);
uniform vec3 c_light : source_color = vec3(0.78, 0.96, 0.38);
uniform vec3 c_core : source_color = vec3(1.0, 0.97, 0.66);
uniform vec3 c_white : source_color = vec3(0.98, 1.0, 0.93);

varying vec2 pxv;

void vertex() {
	pxv = UV;
}

float hs(float i) {
	float v = sin(i * 127.1) * 43758.5453;
	return v - floor(v);
}

// acc: rgb đã nhân alpha + alpha.
void over(inout vec4 acc, vec3 c, float a) {
	acc.rgb = c * a + acc.rgb * (1.0 - a);
	acc.a = a + acc.a * (1.0 - a);
}
void add(inout vec4 acc, vec3 c, float a) {      // "lighter" của canvas
	acc.rgb += c * a;
	acc.a = clamp(acc.a + a * (1.0 - acc.a), 0.0, 1.0);
}
// gradient của glow(): 0 → .85, .3 → .42, .65 → .12, 1 → 0
float glow(float d, float r) {
	float u = d / max(r, 0.001);
	if (u >= 1.0) return 0.0;
	if (u < 0.3) return mix(0.85, 0.42, u / 0.3);
	if (u < 0.65) return mix(0.42, 0.12, (u - 0.3) / 0.35);
	return mix(0.12, 0.0, (u - 0.65) / 0.35);
}

void fragment() {
	vec2 p = floor(pxv) + 0.5;          // khóa theo lưới pixel cho ra chất pixel art
	float x = p.x;
	float y = p.y;
	vec4 acc = vec4(0.0);

	if (beam_mode == 0) {
		float on = step(mod(x - t * dash_speed, dash_period), dash_on);
		float inside = step(abs(pxv.y), line_w * 0.5) * step(0.0, x) * step(x, L);
		if (inside * on > 0.5) over(acc, c_mid, 1.0);
	} else {
		float fl = 1.0 + 0.12 * sin(t * 45.0);
		if (x >= 0.0 && x < L) {
			if (abs(y) <= W * 0.9 * fl) add(acc, c_mid, 0.45);
			if (abs(y) <= W * 0.5 * fl) over(acc, c_main, 1.0);
			float xs = floor(x / 3.0) * 3.0;
			float n = sin(xs * 0.09 - t * 40.0) * sin(xs * 0.031 + t * 13.0);
			if (abs(y) <= W * (0.28 + 0.1 * n)) over(acc, c_light, 1.0);
			if (abs(y) <= max(1.0, W * 0.13)) over(acc, c_core, 1.0);
			// 6 vòng sáng trôi dọc tia
			float ry = W * 0.8 * fl;
			float iry = max(0.001, ry - 2.0 * ry / 6.0);
			for (int i = 0; i < 6; i++) {
				float xc = fract(float(i) / 6.0 + t * 2.2) * L;
				vec2 q = vec2(x - xc, y);
				float o = q.x * q.x / 36.0 + q.y * q.y / (ry * ry);
				float inn = q.x * q.x / 16.0 + q.y * q.y / (iry * iry);
				if (o <= 1.0 && inn > 1.0) over(acc, c_core, 0.85);
			}
			// 2 đường chấm uốn sóng
			float x6 = floor(x / 6.0) * 6.0;
			if (x - x6 < 3.0) {
				for (int i = 0; i < 2; i++) {
					float yy = sin(x6 * 0.05 + t * 25.0 + float(i) * PI) * W * 0.75;
					if (y >= yy - 1.0 && y < yy + 1.0) over(acc, i == 0 ? c_white : c_light, 1.0);
				}
			}
		}
		// miệng phát + điểm chạm
		float d0 = length(vec2(x, y));
		float d1 = length(vec2(x - L, y));
		add(acc, c_light, glow(d0, W * 1.8));
		add(acc, c_main, glow(d1, W * 2.2));
		if (d0 <= W * 0.55) over(acc, c_core, 1.0);
		float r = W * 1.4 * fl;
		float st = 0.0;
		st += step(abs(y), 0.5) * step(abs(x), r);
		st += step(abs(x), 0.5) * step(abs(y), r);
		st += step(abs(x - y), 0.75) * step(abs(x), r * 0.45);
		st += step(abs(x + y), 0.75) * step(abs(x), r * 0.45);
		if (st > 0.0) over(acc, c_white, 1.0);
		// 8 tia lửa bắn ngược từ điểm chạm
		for (int i = 0; i < 8; i++) {
			float aa = PI + (hs(float(i)) - 0.5) * 2.4;
			float l = W * (1.0 + 1.6 * fract(t * 3.0 + hs(float(i) + 3.0)));
			vec2 dir = vec2(cos(aa), sin(aa));
			vec2 q = vec2(x - L, y);
			float along = dot(q, dir);
			float perp = abs(q.x * dir.y - q.y * dir.x);
			if (along >= 0.0 && along <= l && perp <= 1.0) add(acc, c_light, 0.9);
		}
	}

	float a = acc.a * alpha;
	if (a <= 0.004) discard;
	ALBEDO = clamp(acc.rgb / max(acc.a, 0.001), 0.0, 1.0);
	ALPHA = a;
}
