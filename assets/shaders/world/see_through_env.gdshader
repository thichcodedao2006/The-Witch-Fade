// res://assets/shaders/world/see_through_env.gdshader
// Material cho vật cản (cây, nhà): làm mờ cả vật khi nó che người chơi.
// Hai nguồn, lấy giá trị lớn hơn:
//  1. Tự mờ (auto_fade): chiếu tán vật và người chơi xuống đất theo hướng camera,
//     chồng nhau ⇒ vật đang che. Số đo tán của từng cây do tools/fit_tree_fade_bounds.gd ghi.
//  2. SeeThroughZone: SeeThroughTarget gửi tối đa 4 vùng qua fade_zone_0..3 (dùng cho nhà).
shader_type spatial;
render_mode cull_disabled;

uniform sampler2D albedo_texture : source_color, filter_nearest;
uniform vec4 albedo_color : source_color = vec4(1.0);
// Mesh tô màu bằng màu đỉnh (vertex color) thay vì texture.
uniform bool use_vertex_color = false;
// Ngưỡng trong suốt của texture (lá cây cắt hình). 0 = không cắt.
uniform float alpha_scissor : hint_range(0.0, 1.0) = 0.0;
// Tỉ lệ và độ lệch UV, lấy từ vật liệu gốc (uv1_scale, uv1_offset).
uniform vec3 uv1_scale = vec3(1.0);
uniform vec3 uv1_offset = vec3(0.0);

group_uniforms Lam_mo;
// Độ đậm còn lại khi mờ hẳn: 0 = biến mất, 0.35 = còn 35%.
uniform float fade_opacity : hint_range(0.0, 1.0) = 0.35;
// Bóng của vật đang mờ cũng bị dither theo. Tắt = bóng giữ nguyên (tự nhiên hơn).
uniform bool fade_shadow = false;

group_uniforms Tu_mo;
// Tự mờ khi vật che người chơi trên màn hình. Tắt cho vật không bao giờ được mờ.
uniform bool auto_fade = true;
// Phần "dày" của vật (tán lá), tính từ gốc instance: mét ở tỉ lệ 1, nhân theo scale cao của ô.
uniform float occluder_bottom : hint_range(-2.0, 20.0, 0.05) = 1.0;
uniform float occluder_top : hint_range(0.0, 20.0, 0.05) = 3.0;
// Bán kính phần dày (mét ở tỉ lệ 1, nhân theo scale ngang).
uniform float occluder_radius : hint_range(0.1, 10.0, 0.05) = 1.2;
// Tâm tán lá theo local XZ của mesh (tán có thể lệch khỏi gốc, vd. TwistedTree).
uniform vec2 occluder_center = vec2(0.0);
// Mờ mọi vật đứng giữa người chơi và camera trong dải ngang của người chơi,
// không cần tán chạm tới người chơi. Mờ dư hơn nhưng không bao giờ sót (hàng cây dài).
uniform bool fade_corridor = false;
// Chiều cao người chơi tính từ chân (mét).
uniform float player_height : hint_range(0.5, 3.0, 0.05) = 1.6;
// 1 / tan(góc nghiêng camera) = camera_offset.z / camera_offset.y. Offset (0, 30, 30) = 1.
uniform float view_slope : hint_range(0.2, 3.0, 0.01) = 1.0;
// Tô đỏ vật đang mờ để kiểm tra. Tắt khi xong.
uniform bool debug_fade = false;

group_uniforms Gio_La;
// Độ mạnh đung đưa tán lá theo gió. 0 = đứng yên (mặc định cho thân cây, đá, nhà).
uniform float wind_strength : hint_range(0.0, 0.5, 0.01) = 0.0;
// Tốc độ gió thổi qua tán cây.
uniform float wind_speed : hint_range(0.0, 5.0, 0.1) = 1.6;
// Độ cao bắt đầu chịu ảnh hưởng gió (mét theo local Y, giữ gốc/thân dưới đứng yên).
uniform float wind_height_start : hint_range(0.0, 5.0, 0.1) = 1.2;
// Khoảng cao để chuyển dần từ đứng yên -> đung đưa tối đa.
uniform float wind_height_scale : hint_range(0.2, 8.0, 0.1) = 2.5;
// Độ rung lăn tăn từng chùm lá (tần số cao theo đỉnh cục bộ).
uniform float leaf_flutter_strength : hint_range(0.0, 0.25, 0.005) = 0.04;
uniform float leaf_flutter_speed : hint_range(0.0, 10.0, 0.2) = 4.2;
uniform vec2 wind_direction = vec2(1.0, 0.35);
group_uniforms;

// CHÂN người chơi, do SeeThroughTarget gửi mỗi frame.
global uniform vec3 player_world_pos;
// vec4(tâm x, tâm z, bán kính, độ mờ) do SeeThroughTarget gửi
global uniform vec4 fade_zone_0;
global uniform vec4 fade_zone_1;
global uniform vec4 fade_zone_2;
global uniform vec4 fade_zone_3;

varying float v_fade;

float zone_fade(vec3 origin, vec4 z) {
	return distance(origin.xz, z.xy) <= z.z ? z.w : 0.0;
}

// Chiếu xuống đất theo hướng nhìn: điểm cao y hiện trên màn hình đúng chỗ điểm đất lùi về -Z
// một đoạn y * view_slope. Sau phép chiếu, tán vật và người chơi đều là đoạn thẳng dọc trục Z.
float auto_fade_amount(mat4 m) {
	float sxz = length(m[0].xyz);   // scale ngang của instance
	float sy = length(m[1].xyz);    // scale cao của instance
	// Tâm tán ở cao độ gốc, đã tính xoay + scale của ô GridMap.
	vec3 c = (m * vec4(occluder_center.x, 0.0, occluder_center.y, 1.0)).xyz;
	vec3 p = player_world_pos;

	float c_near = c.z - (c.y + occluder_bottom * sy) * view_slope;
	float c_far  = c.z - (c.y + occluder_top * sy) * view_slope;
	float p_near = p.z - p.y * view_slope;
	float p_far  = p.z - (p.y + player_height) * view_slope;

	float gap_z = fade_corridor
		? max(0.0, p_far - c_near)                           // chỉ loại vật nằm hẳn phía trên đầu
		: max(0.0, max(c_far - p_near, p_far - c_near));
	float dist = length(vec2(c.x - p.x, gap_z));
	float r = occluder_radius * sxz;
	float cover = 1.0 - smoothstep(r * 0.7, r, dist);

	// Chỉ mờ vật đứng TRƯỚC người chơi (gần camera hơn). Cho lùi sau tối đa r vì tán lá rộng.
	float in_front = smoothstep(-r, 0.0, c.z - p.z);
	return cover * in_front;
}

// Ma trận Bayer 4x4 cho dither kiểu pixel art
float bayer4(vec2 p) {
	int x = int(mod(p.x, 4.0));
	int y = int(mod(p.y, 4.0));
	int i = x + y * 4;
	float m[16] = float[16](0.0, 8.0, 2.0, 10.0, 12.0, 4.0, 14.0, 6.0,
		3.0, 11.0, 1.0, 9.0, 15.0, 7.0, 13.0, 5.0);
	return (m[i] + 0.5) / 16.0;
}

void vertex() {
	// Gốc instance (với GridMap = tâm ô) → cả vật mờ đồng đều
	vec3 origin = MODEL_MATRIX[3].xyz;
	v_fade = max(max(zone_fade(origin, fade_zone_0), zone_fade(origin, fade_zone_1)),
	             max(zone_fade(origin, fade_zone_2), zone_fade(origin, fade_zone_3)));
	if (auto_fade) {
		v_fade = max(v_fade, auto_fade_amount(MODEL_MATRIX));
	}
	// Bóng mặt trời dùng phép chiếu trực giao, còn camera game là phối cảnh (fov 25),
	// nên ma trận trực giao ⇒ đang vẽ bóng. Đổi camera sang Orthogonal thì bỏ đoạn này.
	if (!fade_shadow && PROJECTION_MATRIX[3][3] > 0.5) {
		v_fade = 0.0;
	}
	UV = UV * uv1_scale.xy + uv1_offset.xy;

	if (wind_strength > 0.0) {
		vec3 world_origin = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
		// Neo phần thấp gần gốc/thân, chỉ cho tán lá phía trên đung đưa
		float height_mask = clamp((VERTEX.y - wind_height_start) / max(wind_height_scale, 0.001), 0.0, 1.0);
		height_mask = height_mask * height_mask;

		// Pha gió khác nhau cho từng ô cây trong GridMap dựa vào tọa độ thế giới
		vec2 wind_dir = length(wind_direction) > 0.001 ? normalize(wind_direction) : vec2(1.0, 0.0);
		float tree_phase = dot(world_origin.xz, vec2(0.37, 0.61));
		float gust = sin(TIME * wind_speed + tree_phase) * 0.65
				+ sin(TIME * wind_speed * 1.9 + tree_phase * 1.7) * 0.35;

		// Đung đưa chính của tán cây theo hướng gió
		vec2 sway_xz = wind_dir * (gust * wind_strength * height_mask);
		VERTEX.xz += sway_xz;
		VERTEX.y -= length(sway_xz) * 0.15;

		// Rung lăn tăn từng cụm lá (dùng tọa độ đỉnh cục bộ để các chùm lá lệch pha nhau)
		if (leaf_flutter_strength > 0.0) {
			float leaf_phase = dot(VERTEX, vec3(3.1, 2.3, 4.7)) + tree_phase;
			float flutter = sin(TIME * leaf_flutter_speed + leaf_phase);
			VERTEX += NORMAL * (flutter * leaf_flutter_strength * height_mask);
		}
	}
}

void fragment() {
	vec4 tex = texture(albedo_texture, UV) * albedo_color;
	if (use_vertex_color) {
		tex.rgb *= COLOR.rgb;
	}
	if (alpha_scissor > 0.0 && tex.a < alpha_scissor) {
		discard;
	}

	// Vật đang che người chơi → mờ cả vật (dither)
	if (v_fade > 0.0 && bayer4(FRAGCOORD.xy) > mix(1.0, fade_opacity, v_fade)) {
		discard;
	}

	// Vẽ hai mặt: mặt sau lật pháp tuyến để ánh sáng đúng
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
	ALBEDO = tex.rgb;
	if (debug_fade) {
		ALBEDO = mix(ALBEDO, vec3(1.0, 0.0, 0.0), v_fade * 0.7);
	}
}