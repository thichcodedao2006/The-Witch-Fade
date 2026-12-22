// Bản của hit_flash.gdshader cho sheet dùng bảng màu (tools/sprite_palette): sprite_texture là ảnh xám 8-bit
// chứa số thứ tự màu, màu thật tra trong palette. Sửa hiệu ứng thì sửa cả hai file.
shader_type spatial;
render_mode unshaded, cull_disabled;

uniform sampler2D sprite_texture : filter_nearest;
// 256 ô × số hàng, ô 0 trong suốt. Mỗi hàng là một bộ màu (vd. mỗi giai đoạn của boss một hàng).
uniform sampler2D palette : source_color, filter_nearest;
uniform int palette_row = 0;
uniform vec4 flash_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform float flash_amount : hint_range(0.0, 1.0) = 0.0;
// Tan biến khi Boss bị hạ (0 = nguyên vẹn, 1 = tan biến hoàn toàn).
uniform float dissolve_amount : hint_range(0.0, 1.0) = 0.0;
uniform vec4 dissolve_edge_color : source_color = vec4(1.0, 0.74, 0.28, 1.0);
uniform float dissolve_edge_width : hint_range(0.01, 0.35) = 0.16;
// Kéo cả sprite về phía camera chừng này mét khi so độ sâu: vẽ nổi trên môi trường (đất, cỏ,
// bậc địa hình) thay vì bị lún mất. 0 = như cũ.
uniform float depth_bias : hint_range(0.0, 4.0) = 0.0;
// depth_bias chỉ áp cho dải chân cao chừng này mét (giảm dần về 0 ở mép trên), để thân trên
// vẫn bị cây / tường phía trước che đúng. 0 = áp cả sprite.
uniform float depth_bias_height : hint_range(0.0, 4.0) = 0.0;

// Làm tối toàn cảnh (ulti, cutscene). 0 = bình thường, 1 = tối hẳn.
// Đăng ký trong Project Settings → Shader Globals (tên world_dim, kiểu float, mặc định 0).
global uniform float world_dim;
// 1 = sprite này không bị làm tối (Player trong lúc ulti).
// Đặt riêng cho từng sprite ở mục Instance Shader Parameters.
instance uniform float dim_exempt = 0.0;
// Nghiêng sprite trong mặt phẳng màn hình (radian) — dùng cho lúc Ong Chúa bay lảo đảo.
instance uniform float sprite_tilt = 0.0;

varying float depth_pull;
varying float foot_h;
varying vec2 v_local_xy;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

void vertex() {
	v_local_xy = VERTEX.xy;
	if (abs(sprite_tilt) > 0.0001) {
		float c = cos(sprite_tilt);
		float s = sin(sprite_tilt);
		vec2 pivot = vec2(0.0, 2.0);
		vec2 rel = VERTEX.xy - pivot;
		VERTEX.xy = vec2(rel.x * c - rel.y * s, rel.x * s + rel.y * c) + pivot;
	}
	float scale_x = length(MODEL_MATRIX[0].xyz);
	float scale_y = length(MODEL_MATRIX[1].xyz);
	float scale_z = length(MODEL_MATRIX[2].xyz);

	// Kéo độ sâu phần thân trên về đúng mặt phẳng đứng tại gốc chân (giữ nguyên hình chiếu spherical billboard)
	// để tránh thân trên ngả về -Z đâm lún vào tường phía sau khi đứng sát tường.
	vec3 cam_back = INV_VIEW_MATRIX[2].xyz;
	float horiz_len = length(vec2(cam_back.x, cam_back.z));
	float tan_pitch = min(max(cam_back.y, 0.0) / max(horiz_len, 0.25), 2.5);
	depth_pull = max(VERTEX.y * scale_y, 0.0) * tan_pitch;
	foot_h = VERTEX.y * scale_y;

	// Billboard giữ scale. Xóa khối này nếu Sprite3D không dùng billboard.
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(
		INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
	MODELVIEW_MATRIX = MODELVIEW_MATRIX * mat4(
		vec4(scale_x, 0.0, 0.0, 0.0),
		vec4(0.0, scale_y, 0.0, 0.0),
		vec4(0.0, 0.0, scale_z, 0.0),
		vec4(0.0, 0.0, 0.0, 1.0));
	MODELVIEW_NORMAL_MATRIX = mat3(MODELVIEW_MATRIX);
}

void fragment() {
	vec4 tex = texelFetch(palette, ivec2(int(texture(sprite_texture, UV).r * 255.0 + 0.5), palette_row), 0);

	// Màu gốc (nhân modulate) → chớp trắng khi trúng đòn
	vec3 col = mix(tex.rgb * COLOR.rgb, flash_color.rgb, flash_amount);

	// Hiệu ứng tan biến pixel-art kèm viền sáng rực (Ong Chúa bị hạ gục)
	if (dissolve_amount > 0.001) {
		float n_fine = hash21(floor(v_local_xy * 12.0));
		float n_coarse = hash21(floor(v_local_xy * 4.5));
		float noise = n_fine * 0.62 + n_coarse * 0.38;
		float height_bias = clamp(v_local_xy.y * 0.16, 0.0, 1.0);
		float mask = noise * 0.62 + height_bias * 0.38;
		float cut = dissolve_amount * (1.0 + dissolve_edge_width);
		float edge = mask - cut;
		if (edge < 0.0) {
			discard;
		}
		if (edge < dissolve_edge_width) {
			float glow = 1.0 - (edge / dissolve_edge_width);
			col = mix(col, dissolve_edge_color.rgb * 2.2, smoothstep(0.0, 0.75, glow));
		}
	}

	// Làm tối toàn cảnh, trừ sprite được miễn
	col *= 1.0 - world_dim * (1.0 - dim_exempt);

	ALBEDO = col;
	ALPHA = tex.a * COLOR.a;
	ALPHA_SCISSOR_THRESHOLD = 0.5;

	// Chỉ dịch độ sâu với camera phối cảnh (tránh làm lệch shadow map trực giao).
	float bias = depth_bias;
	if (depth_bias_height > 0.0) {
		bias *= 1.0 - clamp(foot_h / depth_bias_height, 0.0, 1.0);
	}
	if (depth_pull + bias > 0.0001 && PROJECTION_MATRIX[3][3] < 0.5) {
		float pull = min(depth_pull + bias, length(VERTEX) * 0.5);
		vec3 p = VERTEX - normalize(VERTEX) * pull;
		vec4 clip = PROJECTION_MATRIX * vec4(p, 1.0);
		float ndc_z = clip.z / clip.w;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
		DEPTH = ndc_z * 0.5 + 0.5;
#else
		DEPTH = ndc_z;
#endif
	} else {
		DEPTH = FRAGCOORD.z;
	}
}