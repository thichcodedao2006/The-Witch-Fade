// res://assets/shaders/world/see_through_fade.gdshaderinc
// Phần "mờ khi che người chơi" của see_through_env.gdshader, tách ra cho các shader phụ (lửa, cửa sổ sáng, cá bơi)
// để chúng mờ cùng lúc với căn nhà. Đổi cách mờ ở see_through_env thì đổi cả ở đây.

group_uniforms Tu_mo;
// Độ đậm còn lại khi mờ hẳn: 0 = biến mất, 0.35 = còn 35%.
uniform float fade_opacity : hint_range(0.0, 1.0) = 0.35;
// Phần dày của vật, tính từ gốc: đáy, đỉnh, bán kính, tâm (mét). Để giống vật liệu chính của căn nhà.
uniform float occluder_bottom = 1.0;
uniform float occluder_top = 3.0;
uniform float occluder_radius = 1.2;
uniform vec2 occluder_center = vec2(0.0);
uniform float player_height = 1.6;
uniform float view_slope = 1.0;
group_uniforms;

global uniform vec3 player_world_pos;
global uniform vec4 fade_zone_0;
global uniform vec4 fade_zone_1;
global uniform vec4 fade_zone_2;
global uniform vec4 fade_zone_3;

float see_through_zone(vec3 origin, vec4 z) {
	return distance(origin.xz, z.xy) <= z.z ? z.w : 0.0;
}

// Gọi trong vertex(): độ mờ 0..1 của cả vật.
float see_through_amount(mat4 m) {
	vec3 origin = m[3].xyz;
	float zone = max(max(see_through_zone(origin, fade_zone_0), see_through_zone(origin, fade_zone_1)),
	                 max(see_through_zone(origin, fade_zone_2), see_through_zone(origin, fade_zone_3)));
	float sxz = length(m[0].xyz);
	float sy = length(m[1].xyz);
	vec3 c = (m * vec4(occluder_center.x, 0.0, occluder_center.y, 1.0)).xyz;
	vec3 p = player_world_pos;
	float c_near = c.z - (c.y + occluder_bottom * sy) * view_slope;
	float c_far  = c.z - (c.y + occluder_top * sy) * view_slope;
	float p_near = p.z - p.y * view_slope;
	float p_far  = p.z - (p.y + player_height) * view_slope;
	float gap_z = max(0.0, max(c_far - p_near, p_far - c_near));
	float r = occluder_radius * sxz;
	float cover = 1.0 - smoothstep(r * 0.7, r, length(vec2(c.x - p.x, gap_z)));
	return max(zone, cover * smoothstep(-r, 0.0, c.z - p.z));
}

// Gọi trong fragment(): true = bỏ điểm ảnh này (dither Bayer 4x4, khớp see_through_env).
bool see_through_cut(float fade, vec2 frag) {
	int i = int(mod(frag.x, 4.0)) + int(mod(frag.y, 4.0)) * 4;
	float b[16] = float[16](0.0, 8.0, 2.0, 10.0, 12.0, 4.0, 14.0, 6.0,
		3.0, 11.0, 1.0, 9.0, 15.0, 7.0, 13.0, 5.0);
	return fade > 0.0 && (b[i] + 0.5) / 16.0 > mix(1.0, fade_opacity, fade);
}
