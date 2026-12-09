shader_type spatial;
render_mode unshaded;

// Shader cho 2 trang tĩnh nằm bên dưới trong lúc lật trang 3D:
// Giữ nguyên màu trang gốc ở p = 0 / p = 1 (Zero Pop) và vẽ bóng đổ động mềm
// quét theo vị trí tờ giấy đang uốn cong phía trên.

uniform sampler2D u_tex : source_color, filter_linear;
uniform float u_progress : hint_range(0.0, 1.0) = 0.0;
uniform float u_dir : hint_range(-1.0, 1.0) = 1.0;
uniform float u_side : hint_range(-1.0, 1.0) = 1.0; // -1 = trang tĩnh trái, +1 = trang tĩnh phải

void fragment() {
	vec4 tex_col = texture(u_tex, UV);

	// Tọa độ ngang chuẩn hóa trên cả 2 trang: [-1..0] bên trái, [0..+1] bên phải
	float wx = (u_side > 0.0) ? UV.x : (UV.x - 1.0);

	// Vị trí ngang xấp xỉ của bóng tờ giấy đang quét qua mặt sách
	float fx = sin(clamp(u_progress, 0.0, 1.0) * PI);
	float curl_x = u_dir * cos(u_progress * PI) * 0.85;

	// Vùng bóng đổ mềm từ gáy sách lan ra dưới phần tờ giấy đang nhô lên
	float shadow = 0.0;
	if (u_dir > 0.0) {
		// Lật phải -> trái: khi p < 0.5 bóng ở bên phải (giữa 0..curl_x); khi p > 0.5 bóng ở bên trái (curl_x..0)
		if (u_progress < 0.5) {
			float in_band = smoothstep(curl_x + 0.22, curl_x - 0.12, wx) * smoothstep(-0.08, 0.12, wx);
			shadow = in_band * 0.34;
		} else {
			float in_band = smoothstep(curl_x - 0.22, curl_x + 0.14, wx) * smoothstep(0.08, -0.10, wx);
			shadow = in_band * 0.34;
		}
	} else {
		// Lật trái -> phải: đối xứng
		if (u_progress < 0.5) {
			float in_band = smoothstep(curl_x - 0.22, curl_x + 0.12, wx) * smoothstep(0.08, -0.12, wx);
			shadow = in_band * 0.34;
		} else {
			float in_band = smoothstep(curl_x + 0.22, curl_x - 0.14, wx) * smoothstep(-0.08, 0.10, wx);
			shadow = in_band * 0.34;
		}
	}

	// Bóng mềm quét gần mép gáy theo đỉnh sóng giấy
	float dist_to_crest = abs(wx - curl_x * 0.72);
	float crest_shadow = exp(-dist_to_crest * dist_to_crest * 10.0) * 0.24;

	float total_shadow = clamp((shadow + crest_shadow) * fx, 0.0, 0.42);
	ALBEDO = tex_col.rgb * (1.0 - total_shadow);
	ALPHA = tex_col.a;
}
