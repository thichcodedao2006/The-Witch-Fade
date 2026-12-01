shader_type spatial;
render_mode cull_back;

// Shader xuyên thấu theo từng mảnh (per-fragment) cho tường & vách ngăn cao 6–7m trong hang ong.
// Đọc trực tiếp global uniform player_world_pos do SeeThroughTarget (gắn trên Player) gửi mỗi frame.
// Tự động làm mờ bằng Bayer 4x4 dither CHỈ ĐÚNG phần vách đang chắn giữa camera và nhân vật.
// Trong Editor (camera Orthogonal) hoặc shadow pass (PROJECTION_MATRIX[3][3] > 0.5) luôn hiển thị đặc 100%.

uniform sampler2D albedo_texture : source_color, filter_nearest;
uniform vec4 albedo_color : source_color = vec4(1.0);
uniform bool use_vertex_color = true;
uniform float roughness_val : hint_range(0.0, 1.0, 0.05) = 0.78;

group_uniforms SeeThrough;
uniform bool enable_see_through = true;
// Độ đậm còn lại khi mờ hẳn (0.08 = xuyên thấu sâu 92%, nhìn cực rõ nhân vật và quái xung quanh)
uniform float fade_opacity : hint_range(0.0, 1.0, 0.02) = 0.08;
// Bán kính vùng mở tầm nhìn quanh nhân vật (mét) — mở rộng cho tường cao 13.5m
uniform float cutout_radius : hint_range(1.5, 16.0, 0.25) = 9.5;
// Tỉ lệ độ nghiêng camera: follow_offset.z / follow_offset.y = 36.74 / 21.21 = 1.732
uniform float view_slope : hint_range(0.5, 3.0, 0.01) = 1.732;

global uniform vec3 player_world_pos;

varying vec3 v_world_pos;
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
	// Camera Orthogonal (Editor 3D hoặc Shadow Map của DirectionalLight) có PROJECTION_MATRIX[3][3] > 0.5
	v_is_ortho = step(0.5, PROJECTION_MATRIX[3][3]);
}

void fragment() {
	vec4 tex = texture(albedo_texture, UV) * albedo_color;
	if (use_vertex_color) {
		tex.rgb *= COLOR.rgb;
	}

	if (enable_see_through && v_is_ortho < 0.5) {
		vec3 p = player_world_pos;
		// Chỉ làm mờ các điểm tường nằm PHÍA TRƯỚC nhân vật (gần camera hơn: z > p.z)
		// và cao hơn chân nhân vật để không làm thủng sàn hay tường phía sau lưng nhân vật.
		float in_front = smoothstep(0.35, 1.65, v_world_pos.z - p.z);
		float above_feet = smoothstep(0.10, 0.95, v_world_pos.y - p.y);
		if (in_front > 0.001 && above_feet > 0.001) {
			float player_mid_y = p.y + 1.1;
			// Chiếu điểm tường dọc tia camera về mặt phẳng ngang qua thân nhân vật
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

	ALBEDO = tex.rgb;
	ROUGHNESS = roughness_val;
	SPECULAR = 0.35;
}
