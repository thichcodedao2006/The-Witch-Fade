// res://shaders/hit_flash.gdshader
shader_type spatial;
render_mode unshaded, cull_disabled;

uniform sampler2D sprite_texture : source_color, filter_nearest;
uniform vec4 flash_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform float flash_amount : hint_range(0.0, 1.0) = 0.0;

// Làm tối toàn cảnh (ulti, cutscene). 0 = bình thường, 1 = tối hẳn.
// Đăng ký trong Project Settings → Shader Globals (tên world_dim, kiểu float, mặc định 0).
global uniform float world_dim;
// 1 = sprite này không bị làm tối (Player trong lúc ulti).
// Đặt riêng cho từng sprite ở mục Instance Shader Parameters.
instance uniform float dim_exempt = 0.0;

varying float depth_pull;

void vertex() {
	float scale_x = length(MODEL_MATRIX[0].xyz);
	float scale_y = length(MODEL_MATRIX[1].xyz);
	float scale_z = length(MODEL_MATRIX[2].xyz);

	// Kéo độ sâu phần thân trên về đúng mặt phẳng đứng tại gốc chân (giữ nguyên hình chiếu spherical billboard)
	// để tránh thân trên ngả về -Z đâm lún vào tường phía sau khi đứng sát tường.
	vec3 cam_back = INV_VIEW_MATRIX[2].xyz;
	float horiz_len = length(vec2(cam_back.x, cam_back.z));
	float tan_pitch = min(max(cam_back.y, 0.0) / max(horiz_len, 0.25), 2.5);
	depth_pull = max(VERTEX.y * scale_y, 0.0) * tan_pitch;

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
	vec4 tex = texture(sprite_texture, UV);

	// Màu gốc (nhân modulate) → chớp trắng khi trúng đòn
	vec3 col = mix(tex.rgb * COLOR.rgb, flash_color.rgb, flash_amount);

	// Làm tối toàn cảnh, trừ sprite được miễn
	col *= 1.0 - world_dim * (1.0 - dim_exempt);

	ALBEDO = col;
	ALPHA = tex.a * COLOR.a;
	ALPHA_SCISSOR_THRESHOLD = 0.5;

	// Chỉ dịch độ sâu với camera phối cảnh (tránh làm lệch shadow map trực giao).
	if (depth_pull > 0.0001 && PROJECTION_MATRIX[3][3] < 0.5) {
		float pull = min(depth_pull, length(VERTEX) * 0.5);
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