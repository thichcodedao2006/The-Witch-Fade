// res://assets/shaders/world/see_through_env.gdshader
// Material cho vật cản (cây, nhà, đá, tường): khoét lỗ quanh nhân vật khi vật cản che nhân vật.
// Độ mạnh lỗ (see_through_strength) do see_through_target.gd tính bằng tia từ camera:
// chỉ mở khi nhân vật thật sự bị che, mở / khép dần.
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

group_uniforms Khoet_lo;
// Bán kính lỗ, tính theo chiều cao màn hình (0.15 = 15%).
uniform float cutout_radius : hint_range(0.0, 0.5) = 0.2;
// Độ rộng mép lỗ có hạt lăn tăn (cùng đơn vị với bán kính).
uniform float cutout_softness : hint_range(0.0, 0.2) = 0.06;
// Độ đậm còn lại ở tâm lỗ: 0 = khoét hẳn, 0.3 = mờ còn 30%.
uniform float min_opacity : hint_range(0.0, 1.0) = 0.0;
// Chỉ khoét phần cao hơn chân nhân vật khoảng này (mét), để không khoét mặt đất.
uniform float ground_margin = 0.25;
// Vật cản phải gần camera hơn nhân vật ít nhất khoảng này (mét).
uniform float depth_margin = 0.3;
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

global uniform vec2 player_screen_uv;
global uniform float player_view_dist;
global uniform float player_feet_y;
global uniform float see_through_strength;

// Ma trận Bayer 4x4 cho mép lỗ kiểu pixel art
float bayer4(vec2 p) {
	int x = int(mod(p.x, 4.0));
	int y = int(mod(p.y, 4.0));
	int i = x + y * 4;
	float m[16] = float[16](0.0, 8.0, 2.0, 10.0, 12.0, 4.0, 14.0, 6.0,
		3.0, 11.0, 1.0, 9.0, 15.0, 7.0, 13.0, 5.0);
	return (m[i] + 0.5) / 16.0;
}

void vertex() {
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

	if (see_through_strength > 0.0 && player_view_dist > 0.0) {
		// Khoảng cách tới nhân vật trên màn hình, đã bù tỉ lệ khung hình để lỗ tròn
		vec2 d = SCREEN_UV - player_screen_uv;
		d.x *= VIEWPORT_SIZE.x / VIEWPORT_SIZE.y;
		float screen_dist = length(d);

		vec3 world_pos = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
		bool in_front = -VERTEX.z < player_view_dist - depth_margin;
		bool above_ground = world_pos.y > player_feet_y + ground_margin;

		if (in_front && above_ground) {
			float radius = cutout_radius * see_through_strength;
			// 0 ở tâm lỗ → 1 ở ngoài mép
			float t = smoothstep(radius - cutout_softness, radius, screen_dist);
			float opacity = mix(min_opacity, 1.0, t);
			if (bayer4(FRAGCOORD.xy) > opacity) {
				discard;
			}
		}
	}

	// Vẽ hai mặt: mặt sau lật pháp tuyến để ánh sáng đúng
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
	ALBEDO = tex.rgb;
}