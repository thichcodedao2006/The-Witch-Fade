shader_type spatial;
render_mode cull_disabled;

// Vách đá hang Người giữ lễ (tấm địa hình liền: chân vách → sườn → đỉnh rêu → khối đá tối).
// - Màu chính lấy từ vertex color (tool dựng hang tô đá xám xanh / rêu / ánh lửa / ánh giếng).
// - Texture đá rêu lấy mẫu triplanar theo toạ độ thế giới (không kéo giãn trên sườn dốc); trộn độ sáng + một phần màu gốc.
// - Vẽ cả 2 mặt: sườn quay lưng camera (vách phía Nam mỗi khoang) hiện thành khối đá tối thay vì thủng.
// - Xuyên thấu Bayer 4x4 quanh nhân vật như hive_wall_see_through (đọc global uniform player_world_pos).

uniform sampler2D albedo_texture : source_color, filter_linear_mipmap, repeat_enable;
uniform vec4 albedo_color : source_color = vec4(1.0);
uniform float tex_scale = 0.24;
uniform float detail_strength : hint_range(0.0, 1.0, 0.05) = 0.55;
uniform float texture_color_mix : hint_range(0.0, 1.0, 0.05) = 0.3;
uniform float roughness_val : hint_range(0.0, 1.0, 0.05) = 0.92;
uniform vec4 backface_color : source_color = vec4(0.03, 0.04, 0.042, 1.0);

group_uniforms SeeThrough;
uniform bool enable_see_through = true;
uniform float fade_opacity : hint_range(0.0, 1.0, 0.02) = 0.10;
uniform float cutout_radius : hint_range(1.5, 16.0, 0.25) = 8.0;
// Tỉ lệ độ nghiêng camera: follow_offset.z / follow_offset.y = 36.74 / 21.21 = 1.732
uniform float view_slope : hint_range(0.5, 3.0, 0.01) = 1.732;

global uniform vec3 player_world_pos;

varying vec3 v_world_pos;
varying vec3 v_world_normal;
varying float v_is_ortho;

float bayer4(vec2 p) {
	int x = int(mod(p.x, 4.0));
	int y = int(mod(p.y, 4.0));
	int i = x + y * 4;
	float m[16] = float[16](
		0.0, 8.0, 2.0, 10.0,
		12.0, 4.0, 14.0, 6.0,
		3.0, 11.0, 1.0, 9.0,
		15.0, 7.0, 13.0, 5.0
	);
	return (m[i] + 0.5) / 16.0;
}

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_world_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	v_is_ortho = step(0.5, PROJECTION_MATRIX[3][3]);
}

void fragment() {
	vec3 w = pow(abs(v_world_normal), vec3(4.0));
	w /= max(w.x + w.y + w.z, 0.0001);
	vec3 tx = texture(albedo_texture, v_world_pos.zy * tex_scale).rgb;
	vec3 ty = texture(albedo_texture, v_world_pos.xz * tex_scale).rgb;
	vec3 tz = texture(albedo_texture, v_world_pos.xy * tex_scale).rgb;
	vec3 tex = tx * w.x + ty * w.y + tz * w.z;
	float lum = dot(tex, vec3(0.299, 0.587, 0.114));
	vec3 detail = mix(vec3(lum), tex, texture_color_mix) * 1.8;
	vec3 col = COLOR.rgb * albedo_color.rgb * mix(vec3(1.0), detail, detail_strength);

	if (enable_see_through && v_is_ortho < 0.5) {
		vec3 p = player_world_pos;
		float in_front = smoothstep(0.35, 1.65, v_world_pos.z - p.z);
		float above_feet = smoothstep(0.10, 0.95, v_world_pos.y - p.y);
		if (in_front > 0.001 && above_feet > 0.001) {
			float player_mid_y = p.y + 1.1;
			float proj_z = v_world_pos.z - (v_world_pos.y - player_mid_y) * view_slope;
			float dx = (v_world_pos.x - p.x) * 0.84;
			float dz = (proj_z - p.z) * 0.62;
			float dist = length(vec2(dx, dz));
			float cover = 1.0 - smoothstep(cutout_radius * 0.56, cutout_radius, dist);
			float fade = cover * in_front * above_feet;
			if (fade > 0.01 && bayer4(FRAGCOORD.xy) > mix(1.0, fade_opacity, fade)) {
				discard;
			}
		}
	}

	// Mặt sau (sườn quay lưng camera) → khối đá tối; Godot đã tự lật NORMAL cho mặt sau khi cull_disabled.
	if (!FRONT_FACING) {
		col = backface_color.rgb;
	}
	ALBEDO = col;
	ROUGHNESS = roughness_val;
	SPECULAR = 0.3;
}
