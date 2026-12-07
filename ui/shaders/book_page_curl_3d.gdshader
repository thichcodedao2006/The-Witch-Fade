shader_type spatial;
render_mode unshaded, cull_disabled;

// Shader 3D Realistic Curl (Mode B) cho tờ giấy đang lật của Sổ phù thủy:
// - Bản lề gáy sách tại x = 0.0, trang rộng W = 1.0, cao H = page_height
// - Tích phân trung điểm 24 bước bảo toàn chính xác độ dài cung (không co giãn/méo chữ)
// - Lật góc chéo diag_peel = 0.18 (góc dưới-ngoài nhấc trước)
// - Pháp tuyến 3D tính bằng sai phân hữu hạn (finite-difference normals) -> bắt sáng đỉnh sóng ấm
// - Hai mặt u_front_tex / u_back_tex tự đảo UV đúng chiều đọc (không bao giờ bị lật ngược chữ)

uniform sampler2D u_front_tex : source_color, filter_linear;
uniform sampler2D u_back_tex : source_color, filter_linear;
uniform float u_progress : hint_range(0.0, 1.0) = 0.0;
uniform float u_dir : hint_range(-1.0, 1.0) = 1.0; // +1 = lật tới (E, phải->trái), -1 = lật lùi (Q, trái->phải)
uniform float u_page_height = 1.11976;
uniform float u_diag_peel : hint_range(0.0, 0.35) = 0.18;
uniform float u_curl_amount : hint_range(0.4, 1.6) = 1.12;
uniform float u_elevation = 0.012;

varying vec2 v_uv;
varying vec3 v_world_normal;
varying float v_u;

float local_progress(float v, float p) {
	float tp = clamp(p * (1.0 + u_diag_peel) - v * u_diag_peel, 0.0, 1.0);
	return tp * tp * (3.0 - 2.0 * tp);
}

float page_angle(float s, float tp) {
	float lift_env = sin(tp * PI);
	// Đầu pha lật mép ngoài cuộn lên & uốn cong dẫn hướng; cuối pha mở êm đáp xuống trang đối diện
	float lead = u_curl_amount * lift_env * (1.0 - 0.52 * tp);
	float spine_lag = -0.34 * lift_env * (1.0 - s) * (1.0 - s);
	float outer_curl = lead * pow(s, 1.32);
	// Độ vồng tự nhiên theo công thức y_arch(u) = 0.16 * sin(PI*u) * (1 - 0.25*u)
	float arch_slope = 0.16 * lift_env * (PI * cos(PI * s) * (1.0 - 0.25 * s) - 0.25 * sin(PI * s));
	return clamp(tp * PI + spine_lag + outer_curl + arch_slope * 0.22, -0.14, PI + 0.14);
}

vec3 eval_page(float u, float v, float p, float dir) {
	float tp = local_progress(v, p);
	const int STEPS = 24;
	float du = u / float(STEPS);
	float x = 0.0;
	float y = 0.0;
	for (int i = 0; i < STEPS; i++) {
		float s_mid = (float(i) + 0.5) * du;
		float th = page_angle(s_mid, tp);
		x += cos(th) * du;
		y += sin(th) * du;
	}
	float z = (0.5 - v) * u_page_height;
	return vec3(x * dir, y + u_elevation, z);
}

void vertex() {
	// PlaneMesh kích thước (1.0, u_page_height):
	// VERTEX.x ∈ [-0.5, 0.5] -> u ∈ [0, 1] (0 = gáy, 1 = mép ngoài)
	// VERTEX.z ∈ [-H/2, H/2] -> v ∈ [0, 1] (0 = đáy trang +Z, 1 = đỉnh trang -Z)
	float u = clamp(VERTEX.x + 0.5, 0.0, 1.0);
	float v = clamp(0.5 - (VERTEX.z / u_page_height), 0.0, 1.0);
	v_u = u;
	v_uv = vec2(u, 1.0 - v); // UV.y = 0 ở đỉnh trang, 1 ở đáy trang

	vec3 p0 = eval_page(u, v, u_progress, u_dir);

	// Sai phân hữu hạn tính pháp tuyến 3D thực theo thời gian thực
	float eps = 0.008;
	vec3 pu = (u + eps <= 1.0)
		? (eval_page(u + eps, v, u_progress, u_dir) - p0) / eps
		: (p0 - eval_page(u - eps, v, u_progress, u_dir)) / eps;
	vec3 pv = (v + eps <= 1.0)
		? (eval_page(u, v + eps, u_progress, u_dir) - p0) / eps
		: (p0 - eval_page(u, v - eps, u_progress, u_dir)) / eps;

	vec3 n = normalize(cross(pu, pv)) * u_dir;
	VERTEX = p0;
	NORMAL = n;
	v_world_normal = n;
}

void fragment() {
	// Xác định mặt trước (trang nguồn) hay mặt sau (trang đích ở phía đối diện)
	bool is_front_side = (u_dir > 0.0) ? FRONT_FACING : (!FRONT_FACING);

	// Bất kỳ mặt nào đang hiển thị ở bên phải (FRONT_FACING) dùng u thuận; bên trái dùng (1 - u)
	// -> Chữ và hình ảnh luôn đúng chiều đọc ở cả 2 mặt và cả 2 chiều lật Q / E!
	vec2 sample_uv = FRONT_FACING ? vec2(v_uv.x, v_uv.y) : vec2(1.0 - v_uv.x, v_uv.y);
	vec4 tex_col = is_front_side
		? texture(u_front_tex, clamp(sample_uv, vec2(0.001), vec2(0.999)))
		: texture(u_back_tex, clamp(sample_uv, vec2(0.001), vec2(0.999)));

	// Pháp tuyến luôn hướng lên phía mắt nhìn cho cả 2 mặt tờ giấy
	vec3 n = normalize(v_world_normal);
	if (!is_front_side) {
		n = -n;
	}
	if (n.y < 0.0) {
		n = -n;
	}

	// Ánh sáng vàng ấm bắt sáng đỉnh sóng giấy + tối nhẹ khe gáy
	vec3 key_dir = normalize(vec3(-0.32 * u_dir, 0.88, -0.34));
	float ndotl = max(dot(n, key_dir), 0.0);
	float rel_light = clamp(0.66 + 0.40 * (ndotl / key_dir.y), 0.56, 1.15);

	// Điểm sáng ấm dịu trên đỉnh uốn cong của tờ giấy (giấy cổ roughness ~0.82)
	vec3 half_vec = normalize(key_dir + vec3(0.0, 1.0, 0.0));
	float spec = pow(max(dot(n, half_vec), 0.0), 16.0) * 0.085;

	// Làm tối nhẹ sát gáy khi tờ giấy dựng đứng
	float spine_ao = mix(0.84, 1.0, smoothstep(0.0, 0.16, v_u));

	// Nội suy mượt về màu gốc tại p = 0 và p = 1 -> Zero Pop khi chuyển 2D <-> 3D
	float fx = sin(clamp(u_progress, 0.0, 1.0) * PI);
	vec3 lit = tex_col.rgb * rel_light * spine_ao + vec3(1.0, 0.93, 0.78) * spec;
	ALBEDO = mix(tex_col.rgb, lit, fx);
	ALPHA = tex_col.a;
}
