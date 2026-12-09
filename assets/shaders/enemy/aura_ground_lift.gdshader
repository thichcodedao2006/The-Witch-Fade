// Aura billboard dưới chân boss (Ong chúa Phase 2): hình vẫn đứng quay về camera như sprite thường,
// nhưng phần thấp hơn pull_from (m, tính từ gốc node) được kéo ĐỘ SÂU về phía camera
// để mặt sàn không che vòng lửa. Vị trí trên màn hình không đổi.
// Gán qua material_override; sprite_texture do script đồng bộ theo frame.
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;

uniform sampler2D sprite_texture : source_color, filter_nearest;
// Từ độ cao này (m, trục dọc của sprite) trở xuống bắt đầu kéo.
uniform float pull_from = 0.25;
// Mỗi mét thấp hơn pull_from kéo về phía camera chừng này mét (camera nghiêng ~30° cần ~1.8).
uniform float pull_per_m = 2.0;

varying float local_y;

void vertex() {
	local_y = VERTEX.y;
	// Billboard giữ scale (giống hit_flash.gdshader).
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(
		INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
	MODELVIEW_MATRIX = MODELVIEW_MATRIX * mat4(
		vec4(length(MODEL_MATRIX[0].xyz), 0.0, 0.0, 0.0),
		vec4(0.0, length(MODEL_MATRIX[1].xyz), 0.0, 0.0),
		vec4(0.0, 0.0, length(MODEL_MATRIX[2].xyz), 0.0),
		vec4(0.0, 0.0, 0.0, 1.0));
	MODELVIEW_NORMAL_MATRIX = mat3(MODELVIEW_MATRIX);
}

void fragment() {
	vec4 tex = texture(sprite_texture, UV);
	ALBEDO = tex.rgb * COLOR.rgb;
	ALPHA = tex.a * COLOR.a;

	float pull = max(pull_from - local_y, 0.0) * pull_per_m;
	vec3 p = VERTEX - normalize(VERTEX) * min(pull, length(VERTEX) * 0.5);
	vec4 clip = PROJECTION_MATRIX * vec4(p, 1.0);
	float ndc_z = clip.z / clip.w;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	DEPTH = ndc_z * 0.5 + 0.5;
#else
	DEPTH = ndc_z;
#endif
}
