shader_type spatial;
render_mode cull_back, depth_draw_always;

// Realistic crystal-clear HD-2D water shader (GL Compatibility, Mobile & Forward+).
// Designed for high underwater visibility (fish, aquatic life, fishing side quests)
// with zero overhead glare in the 3D Editor.
//   - Gentle 3-wave Gerstner swell (world-space seamless)
//   - True vertical water depth reconstructed from depth buffer (angle-independent!)
//   - Physical per-channel Beer-Lambert RGB absorption (red fades first, cyan/blue stays crystal clear)
//   - Depth-guarded screen-space liquid refraction (zero ghosting around banks/props)
//   - Dual-layer horizontally-stretched smooth ripples + micro-ripple detail
//   - Bright & dark underwater caustics dancing on shallow/mid seabed & creatures
//   - Slope-driven glossy liquid highlight ribbons (zero flat-plane glare from above!)
//   - Physical Schlick Fresnel sky reflection + crisp contact shoreline foam

group_uniforms Colors;
uniform vec4 color_shallow : source_color = vec4(0.46, 0.84, 0.86, 1.0);
uniform vec4 color_mid : source_color = vec4(0.24, 0.62, 0.78, 1.0);
uniform vec4 color_deep : source_color = vec4(0.13, 0.36, 0.58, 1.0);
uniform vec4 color_foam : source_color = vec4(0.88, 0.97, 1.0, 1.0);
uniform vec4 sky_reflect_color : source_color = vec4(0.78, 0.91, 0.98, 1.0);
uniform vec4 highlight_color : source_color = vec4(0.96, 0.99, 1.0, 1.0);

group_uniforms ClarityAndDepth;
// Controls how quickly light is absorbed with vertical depth (lower = clearer deeper water for fish!)
uniform float water_absorption : hint_range(0.05, 2.0, 0.02) = 0.55;
// Per-channel RGB extinction (water absorbs red fastest, green mid, blue slowest -> natural aqua tint)
uniform vec3 absorption_rgb = vec3(0.30, 0.10, 0.06);
uniform float depth_offset : hint_range(-2.0, 2.0, 0.05) = 0.0;
uniform float shallow_depth : hint_range(0.5, 10.0, 0.1) = 2.8;
uniform float deep_depth : hint_range(2.0, 30.0, 0.5) = 12.0;
uniform float refraction_strength : hint_range(0.0, 0.08, 0.002) = 0.016;

group_uniforms RipplesAndNormals;
uniform vec2 ripple_scale = vec2(0.05, 0.15);
uniform float ripple_speed : hint_range(0.0, 0.4, 0.005) = 0.038;
uniform vec2 ripple_dir_a = vec2(1.0, 0.22);
uniform vec2 ripple_dir_b = vec2(-0.78, 0.42);
uniform float normal_strength : hint_range(0.0, 1.5, 0.02) = 0.72;
uniform float micro_ripple_strength : hint_range(0.0, 0.6, 0.02) = 0.22;
uniform sampler2D normal_map_a : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D normal_map_b : hint_normal, filter_linear_mipmap, repeat_enable;

group_uniforms SurfaceHighlights;
uniform float water_roughness : hint_range(0.08, 0.8, 0.02) = 0.22;
uniform float fresnel_strength : hint_range(0.0, 0.8, 0.02) = 0.38;
// Direction in XZ that catches bright liquid highlight ribbons on ripple crests
uniform vec2 highlight_direction = vec2(-0.25, 1.0);
uniform float highlight_threshold : hint_range(0.05, 0.6, 0.01) = 0.17;
uniform float highlight_softness : hint_range(0.02, 0.3, 0.01) = 0.09;
uniform float highlight_strength : hint_range(0.0, 1.0, 0.02) = 0.62;
// Subtle shadow on the back-slope of ripples for 3D liquid volume
uniform float ripple_shadow_strength : hint_range(0.0, 0.5, 0.02) = 0.16;
uniform float emission_strength : hint_range(0.0, 0.4, 0.01) = 0.14;

group_uniforms Caustics;
uniform float caustics_strength : hint_range(0.0, 0.8, 0.02) = 0.26;
uniform float caustics_scale : hint_range(0.02, 1.0, 0.01) = 0.16;
uniform float caustics_speed : hint_range(0.0, 0.4, 0.005) = 0.05;
uniform vec4 caustics_color : source_color = vec4(0.86, 0.98, 1.0, 1.0);
uniform sampler2D caustics_noise : hint_default_black, filter_linear_mipmap, repeat_enable;

group_uniforms ShoreFoam;
uniform float foam_depth : hint_range(0.05, 1.5, 0.02) = 0.30;
uniform float foam_edge_softness : hint_range(0.01, 0.4, 0.01) = 0.08;
uniform float foam_noise_strength : hint_range(0.0, 1.0, 0.05) = 0.35;
uniform float foam_opacity : hint_range(0.0, 1.0, 0.05) = 0.82;

group_uniforms Waves;
uniform float wave_speed : hint_range(0.0, 2.0, 0.05) = 0.32;
uniform float wave_height_scale : hint_range(0.0, 1.0, 0.02) = 0.12;
uniform vec4 wave_a = vec4(1.0, 0.4, 0.12, 12.0);
uniform vec4 wave_b = vec4(-0.4, 0.5, 0.10, 9.5);
uniform vec4 wave_c = vec4(0.3, -1.0, 0.09, 15.0);

group_uniforms;
uniform sampler2D screen_texture : hint_screen_texture, repeat_disable, filter_linear;
uniform sampler2D depth_texture : hint_depth_texture, repeat_disable, filter_nearest;

varying vec3 v_tangent;
varying vec3 v_binormal;
varying vec3 v_normal;
varying vec3 v_world_pos;

vec4 wave(vec4 parameter, vec2 position, float time, inout vec3 tangent, inout vec3 binormal) {
	float wave_steepness = parameter.z;
	float wave_length = max(parameter.w, 0.001);
	float k = 6.28318530718 / wave_length;
	float c = sqrt(9.8 / k);
	vec2 d = normalize(parameter.xy);
	float f = k * (dot(d, position) - c * time);
	float a = wave_steepness / k;
	float s = wave_steepness * sin(f);
	float cs = wave_steepness * cos(f);
	tangent += normalize(vec3(1.0 - d.x * d.x * s, d.x * cs * wave_height_scale, -d.x * d.y * s));
	binormal += normalize(vec3(-d.x * d.y * s, d.y * cs * wave_height_scale, 1.0 - d.y * d.y * s));
	return vec4(d.x * (a * cos(f)), a * sin(f) * wave_height_scale, d.y * (a * cos(f)), 0.0);
}

bool is_sky_depth(float depth_tex) {
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	return depth_tex >= 0.9999;
#else
	return depth_tex <= 0.0001;
#endif
}

vec3 reconstruct_world_pos(mat4 inv_proj, mat4 inv_view, vec2 uv, float depth_tex) {
	vec3 ndc;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	ndc = vec3(uv, depth_tex) * 2.0 - 1.0;
#else
	ndc = vec3(uv * 2.0 - 1.0, depth_tex);
#endif
	vec4 view = inv_proj * vec4(ndc, 1.0);
	view.xyz /= view.w;
	return (inv_view * vec4(view.xyz, 1.0)).xyz;
}

void vertex() {
	vec4 world_vertex = MODEL_MATRIX * vec4(VERTEX, 1.0);
	float time = -TIME * wave_speed;

	vec4 v = world_vertex;
	vec3 vt = vec3(0.0);
	vec3 vb = vec3(0.0);
	v += wave(wave_a, world_vertex.xz, time, vt, vb);
	v += wave(wave_b, world_vertex.xz, time, vt, vb);
	v += wave(wave_c, world_vertex.xz, time, vt, vb);

	v_tangent = normalize(vt);
	v_binormal = normalize(vb);
	v_normal = normalize(cross(v_binormal, v_tangent));
	v_world_pos = v.xyz;

	mat4 inv_model = inverse(MODEL_MATRIX);
	vec4 local_vertex = inv_model * v;
	mat3 inv_model_rot = mat3(inv_model);
	TANGENT = normalize(inv_model_rot * v_tangent);
	BINORMAL = normalize(inv_model_rot * v_binormal);
	NORMAL = normalize(inv_model_rot * v_normal);
	VERTEX = local_vertex.xyz;
	UV = world_vertex.xz;
}

void fragment() {
	float t = TIME * ripple_speed;
	vec2 world_xz = v_world_pos.xz;
	float view_dist = max(-VERTEX.z, 0.01);
	// Smoothly calm distant specular/foam when zoomed far out in the 3D Editor
	float dist_fade = smoothstep(45.0, 170.0, view_dist);
	float close_detail = 1.0 - smoothstep(30.0, 110.0, view_dist);

	// 1. Multi-scale smooth liquid ripples (horizontally elongated like calm realistic water)
	vec2 uv_a = world_xz * ripple_scale + normalize(ripple_dir_a) * t;
	vec2 uv_b = world_xz * (ripple_scale * 1.63) + normalize(ripple_dir_b) * (t * 0.85) + vec2(0.37, 0.61);
	vec2 uv_micro = world_xz * (ripple_scale * 3.1) + vec2(t * 1.1, -t * 0.9) + vec2(0.19, 0.73);

	vec3 nm_a = texture(normal_map_a, uv_a).rgb * 2.0 - 1.0;
	vec3 nm_b = texture(normal_map_b, uv_b).rgb * 2.0 - 1.0;
	vec2 nm_micro = (texture(normal_map_b, uv_micro).rg * 2.0 - 1.0) * micro_ripple_strength * close_detail;

	vec2 ripple_xy = (nm_a.xy + nm_b.xy) * normal_strength + nm_micro;
	vec3 n_ts = normalize(vec3(ripple_xy, max(nm_a.z * nm_b.z, 0.2)));
	NORMAL_MAP = n_ts * 0.5 + 0.5;
	NORMAL_MAP_DEPTH = mix(1.0, 0.35, dist_fade);

	vec3 wt = normalize(v_tangent);
	vec3 wb = normalize(v_binormal);
	vec3 wn = normalize(v_normal);
	vec3 world_normal = normalize(wt * n_ts.x + wb * n_ts.y + wn * n_ts.z);
	vec3 view_dir_world = normalize((INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz);

	// 2. True vertical water depth & depth-guarded screen-space refraction
	float raw_depth_tex = texture(depth_texture, SCREEN_UV).r;
	bool raw_is_sky = is_sky_depth(raw_depth_tex);
	vec3 raw_world = raw_is_sky ? vec3(v_world_pos.x, v_world_pos.y - 50.0, v_world_pos.z)
		: reconstruct_world_pos(INV_PROJECTION_MATRIX, INV_VIEW_MATRIX, SCREEN_UV, raw_depth_tex);
	float raw_vdepth = raw_is_sky ? 50.0 : max(0.0, v_world_pos.y - raw_world.y);

	// Fade refraction to 0 right at the shore so dry bank pixels never smear into the water
	float shore_ref_fade = smoothstep(0.0, 0.5, raw_vdepth) * (1.0 - dist_fade * 0.7);
	vec2 ref_offset = n_ts.xy * refraction_strength * shore_ref_fade;
	vec2 ref_uv = clamp(SCREEN_UV + ref_offset, vec2(0.001), vec2(0.999));

	float ref_depth_tex = texture(depth_texture, ref_uv).r;
	bool ref_is_sky = is_sky_depth(ref_depth_tex);
	vec3 ref_world = ref_is_sky ? vec3(v_world_pos.x, v_world_pos.y - 50.0, v_world_pos.z)
		: reconstruct_world_pos(INV_PROJECTION_MATRIX, INV_VIEW_MATRIX, ref_uv, ref_depth_tex);

	vec2 final_uv = ref_uv;
	bool final_is_sky = ref_is_sky;
	float vertical_depth = ref_is_sky ? 50.0 : max(0.0, v_world_pos.y - ref_world.y);

	// Reject refracted sample if it hit an object ABOVE the water surface (banks, bridges, characters)
	if (!ref_is_sky && ref_world.y >= v_world_pos.y - 0.03) {
		final_uv = SCREEN_UV;
		final_is_sky = raw_is_sky;
		vertical_depth = raw_vdepth;
	}

	float effective_depth = max(0.0, vertical_depth + depth_offset);
	vec3 seabed_color = final_is_sky ? color_deep.rgb : texture(screen_texture, final_uv).rgb;

	// 3. Physical per-channel Beer-Lambert RGB absorption (keeps shallow & mid ponds crystal clear!)
	vec3 rgb_trans = final_is_sky ? vec3(0.0) : exp(-effective_depth * absorption_rgb * water_absorption);
	float avg_clarity = clamp(dot(rgb_trans, vec3(0.25, 0.45, 0.30)), 0.0, 1.0);

	float shallow_to_mid = smoothstep(0.0, shallow_depth, effective_depth);
	float mid_to_deep = smoothstep(shallow_depth * 0.7, deep_depth, effective_depth);
	vec3 water_body = mix(color_shallow.rgb, color_mid.rgb, shallow_to_mid);
	water_body = mix(water_body, color_deep.rgb, mid_to_deep);

	// 4. Underwater caustics (both bright filaments & soft dark troughs on seabed & swimming fish)
	float ct = TIME * caustics_speed;
	vec2 c_uv1 = world_xz * caustics_scale + vec2(ct * 0.8, ct * 0.35) + n_ts.xy * 0.10;
	vec2 c_uv2 = world_xz * (caustics_scale * 1.35) + vec2(-ct * 0.65, ct * 0.5) - n_ts.xy * 0.10 + vec2(0.41, 0.23);
	float c1 = texture(caustics_noise, c_uv1).r;
	float c2 = texture(caustics_noise, c_uv2).r;
	float caustics_web = pow(clamp(1.0 - abs(c1 - c2) * 2.3, 0.0, 1.0), 3.0) * (c1 + c2) * 0.5;
	float caustics_mask = final_is_sky ? 0.0 : smoothstep(0.08, 0.45, effective_depth) * avg_clarity * close_detail;

	vec3 underwater_lit = seabed_color * rgb_trans;
	// Subtle caustic light-and-shadow modulation on the visible seabed
	underwater_lit *= 1.0 + (caustics_web - 0.14) * caustics_strength * 0.9 * caustics_mask;
	underwater_lit += caustics_color.rgb * caustics_web * caustics_strength * 0.65 * caustics_mask;

	// 5. Realistic slope-driven liquid highlights & physical Schlick Fresnel (ZERO glare from above!)
	float ndotv = clamp(dot(world_normal, view_dir_world), 0.0, 1.0);
	// Physical dielectric Fresnel: ~2% when looking straight down (ultra clear!), stronger at grazing angles
	float fresnel = (0.02 + 0.98 * pow(1.0 - ndotv, 5.0)) * fresnel_strength * (1.0 - dist_fade * 0.65);

	// Liquid specular ribbons strictly follow curved ripple slopes (flat / distant mipmapped water = 0.0!)
	vec2 h_dir = normalize(highlight_direction);
	float ripple_tilt = dot(n_ts.xy, h_dir);
	float liquid_ribbon = smoothstep(highlight_threshold, highlight_threshold + highlight_softness, ripple_tilt) * close_detail;
	// Soft dark curvature on the opposite slope of each ripple for 3D liquid volume
	float ripple_shadow = 1.0 - smoothstep(0.04, 0.28, -ripple_tilt) * ripple_shadow_strength * close_detail;

	// Energy-conserving reflection blend (prevents additive HDR blowout into bloom!)
	float refl_weight = clamp(fresnel + liquid_ribbon * highlight_strength, 0.0, 0.78);
	vec3 surface_reflection = sky_reflect_color.rgb * fresnel
		+ highlight_color.rgb * (liquid_ribbon * highlight_strength);
	surface_reflection = min(surface_reflection, vec3(0.82));

	// 6. Crisp contact shoreline & object foam rim (fades safely at extreme 3D Editor overview distance)
	float foam_dist_fade = 1.0 - smoothstep(85.0, 165.0, view_dist);
	float foam = 0.0;
	if (!final_is_sky && foam_dist_fade > 0.001) {
		float foam_n = (c1 + c2) * 0.5;
		float noisy_depth = effective_depth - (foam_n - 0.5) * foam_depth * foam_noise_strength;
		float contact_rim = 1.0 - smoothstep(0.0, foam_depth * 0.38, effective_depth);
		float outer_foam = 1.0 - smoothstep(foam_depth * 0.32, foam_depth + foam_edge_softness, noisy_depth);
		foam = clamp(max(contact_rim, outer_foam * 0.65) * foam_opacity * foam_dist_fade, 0.0, 1.0);
	}

	// 7. Physically balanced final output:
	// - Water volume scatter (1 - rgb_trans) & foam go to ALBEDO for natural scene shadows & sunlight
	// - Already-lit transmitted seabed + controlled liquid reflections go to EMISSION (kept safely < 1.0)
	vec3 water_scatter = water_body * (vec3(1.0) - rgb_trans) * ripple_shadow;
	ALBEDO = mix(water_scatter * (1.0 - refl_weight * 0.5), color_foam.rgb, foam);

	vec3 transmitted = underwater_lit * (1.0 - refl_weight) * mix(1.0, ripple_shadow, 0.35);
	vec3 deep_ambient = water_scatter * emission_strength;
	vec3 surface_emission = transmitted + deep_ambient + surface_reflection * (1.0 - foam * 0.75);
	EMISSION = mix(min(surface_emission, vec3(0.88)), color_foam.rgb * (0.28 + emission_strength), foam * 0.8);

	// Distance-anti-aliased roughness & restrained specular prevent overhead sky/sun glare in 3D Editor
	ROUGHNESS = mix(mix(water_roughness, 0.65, dist_fade), 0.72, foam);
	SPECULAR = mix(mix(0.28, 0.04, dist_fade), 0.12, foam);
	METALLIC = 0.0;
}
