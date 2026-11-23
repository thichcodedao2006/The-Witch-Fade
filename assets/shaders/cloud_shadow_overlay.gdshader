shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_front, depth_test_disabled, shadows_disabled, unshaded;

// ====================================================================
// Cloud Shadow Overlay — Semi-transparent plane hovering just above ground.
// Produces isolated, rounded, puffy cumulus cloud shadows that drift
// gently across the terrain. Fully transparent (alpha-based) so shadow
// darkness is infinitely adjustable without affecting scene lighting.
// ====================================================================

group_uniforms Appearance;
uniform vec4 shadow_color : source_color = vec4(0.06, 0.08, 0.14, 0.28);
uniform float edge_softness : hint_range(0.1, 0.9) = 0.55;

group_uniforms CloudShape;
uniform float cloud_radius : hint_range(1.5, 12.0) = 4.0;
uniform float cell_spacing : hint_range(12.0, 60.0) = 28.0;
uniform float cloud_probability : hint_range(0.1, 1.0) = 0.65;

group_uniforms Motion;
uniform float drift_speed : hint_range(0.0, 4.0) = 0.9;
uniform vec2 wind_direction = vec2(1.0, 0.35);

group_uniforms Volume;
// Nửa kích thước của BoxMesh (ví dụ BoxMesh 160x80x160 -> half_extents = 80, 40, 80).
uniform vec3 box_half_extents = vec3(80.0, 40.0, 80.0);
// Khoảng mờ dần ở mép ngoài vùng chiếu bóng mây (mét).
uniform float edge_fade : hint_range(0.0, 30.0) = 12.0;

uniform sampler2D depth_texture : hint_depth_texture, filter_nearest, repeat_disable;

void vertex() {
}

// Robust 2D Hash without sine (David Hoskins hash — 100% stable across all GPUs)
vec2 hash2(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * vec3(0.1031, 0.1030, 0.0973));
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.xx + p3.yz) * p3.zy);
}

// Single rounded puffy lobe with soft feathered edge
float puff(vec2 diff, float radius, float softness) {
	float d = length(diff);
	float inner_r = radius * (1.0 - softness);
	return 1.0 - smoothstep(inner_r, radius, d);
}

float get_cloud(vec2 pos) {
	vec2 cell = floor(pos / cell_spacing);
	vec2 local = pos - cell * cell_spacing;

	float best = 0.0;

	for (int dy = -1; dy <= 1; ++dy) {
		for (int dx = -1; dx <= 1; ++dx) {
			vec2 neighbor = cell + vec2(float(dx), float(dy));
			vec2 rnd = hash2(neighbor);

			// Some cells are empty sky (controlled by cloud_probability)
			if (rnd.x > cloud_probability) {
				continue;
			}

			// Cloud center jittered inside cell
			vec2 center = vec2(float(dx), float(dy)) * cell_spacing
			             + (rnd * 0.5 + 0.25) * cell_spacing;
			vec2 diff = local - center;

			// Per-cloud radius variation (85%-125% of base radius)
			float r = cloud_radius * (0.85 + rnd.y * 0.4);

			// Angular wobble for organic cumulus silhouette
			float angle = atan(diff.y, diff.x);
			float wobble = 1.0
			  + sin(angle * 3.0 + rnd.y * 6.28) * 0.14
			  + cos(angle * 5.0 - rnd.x * 6.28) * 0.09;

			// Main central lobe
			float c_main = puff(diff, r * wobble, edge_softness);

			// Secondary puffy lobe offset
			vec2 off1 = vec2(cos(rnd.x * 6.28), sin(rnd.x * 6.28)) * (r * 0.45);
			float c1 = puff(diff - off1, r * 0.75, edge_softness);

			// Tertiary puffy lobe offset
			vec2 off2 = vec2(-sin(rnd.y * 6.28), cos(rnd.y * 6.28)) * (r * 0.40);
			float c2 = puff(diff - off2, r * 0.70, edge_softness);

			float cluster = clamp(c_main + c1 * 0.65 + c2 * 0.55, 0.0, 1.0);
			best = max(best, cluster);
		}
	}

	return best;
}

void fragment() {
	float depth = texture(depth_texture, SCREEN_UV).r;
	// Bỏ qua bầu trời (far plane trong GL Compatibility = 1.0)
	if (depth >= 0.9999) {
		discard;
	}

	// Tái tạo tọa độ thế giới của bề mặt địa hình (NDC z trong OpenGL/GL Compatibility là [-1, 1])
	vec3 ndc = vec3(SCREEN_UV * 2.0 - 1.0, depth * 2.0 - 1.0);
	vec4 view_pos = INV_PROJECTION_MATRIX * vec4(ndc, 1.0);
	view_pos.xyz /= view_pos.w;
	vec3 world_pos = (INV_VIEW_MATRIX * vec4(view_pos.xyz, 1.0)).xyz;

	// Chỉ chiếu trong phạm vi BoxMesh xung quanh node
	vec3 rel = abs(world_pos - NODE_POSITION_WORLD);
	if (any(greaterThan(rel, box_half_extents))) {
		discard;
	}

	vec2 wind = normalize(wind_direction);
	vec2 sample_pos = world_pos.xz - wind * (TIME * drift_speed);

	float cloud = get_cloud(sample_pos);
	if (cloud < 0.01) {
		discard;
	}

	float fade_x = 1.0 - smoothstep(max(box_half_extents.x - edge_fade, 0.0), box_half_extents.x, rel.x);
	float fade_z = 1.0 - smoothstep(max(box_half_extents.z - edge_fade, 0.0), box_half_extents.z, rel.z);

	ALBEDO = shadow_color.rgb;
	ALPHA = cloud * shadow_color.a * fade_x * fade_z;
}
