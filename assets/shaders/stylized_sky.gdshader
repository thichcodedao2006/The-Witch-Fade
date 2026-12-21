shader_type sky;

// Trời tối dần + ám màu theo giai đoạn boss (ScreenFX.set_phase_darkness).
// Đăng ký trong Project Settings → Shader Globals: sky_dim (float, 0), sky_tint (color, trắng).
global uniform float sky_dim;
global uniform vec4 sky_tint;

group_uniforms SkyColors;
uniform vec3 sky_top_color : source_color = vec3(0.28, 0.46, 0.76);
uniform vec3 sky_horizon_color : source_color = vec3(0.96, 0.68, 0.48);
uniform vec3 ground_bottom_color : source_color = vec3(0.18, 0.16, 0.22);
uniform vec3 ground_horizon_color : source_color = vec3(0.48, 0.38, 0.32);

group_uniforms Sun;
uniform vec3 sun_color : source_color = vec3(1.0, 0.92, 0.75);
uniform float sun_disk_size : hint_range(0.01, 0.2) = 0.04;
uniform float sun_halo_size : hint_range(0.1, 1.5) = 0.45;

group_uniforms Clouds;
uniform vec3 cloud_color_sun : source_color = vec3(1.0, 0.94, 0.86);
uniform vec3 cloud_color_shadow : source_color = vec3(0.52, 0.46, 0.62);
uniform vec3 cloud_rim_color : source_color = vec3(1.0, 0.80, 0.50);

uniform float cloud_coverage : hint_range(0.1, 0.9) = 0.48;
uniform float cloud_scale : hint_range(0.5, 6.0) = 2.2;
uniform float cloud_speed : hint_range(0.0, 0.1) = 0.025;
uniform vec2 wind_direction = vec2(1.0, 0.35);

uniform float cloud_layer2_speed : hint_range(0.0, 0.1) = 0.012;
uniform float cloud_layer2_scale : hint_range(0.5, 8.0) = 3.5;

// Noise functions
float hash(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(hash(i + vec2(0.0, 0.0)), hash(i + vec2(1.0, 0.0)), u.x),
		mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), u.x),
		u.y
	);
}

float fbm(vec2 p) {
	float v = 0.0;
	float a = 0.5;
	vec2 shift = vec2(100.0);
	mat2 rot = mat2(vec2(cos(0.5), sin(0.5)), vec2(-sin(0.5), cos(0.5)));
	for (int i = 0; i < 4; ++i) {
		v += a * noise(p);
		p = rot * p * 2.0 + shift;
		a *= 0.5;
	}
	return v;
}

// Domain-warped billowy noise for fluffy stylized cumulus clouds
float cloud_noise(vec2 p) {
	vec2 q = vec2(fbm(p), fbm(p + vec2(5.2, 1.3)));
	vec2 r = vec2(fbm(p + 2.0 * q + vec2(1.7, 9.2)), fbm(p + 2.0 * q + vec2(8.3, 2.8)));
	return fbm(p + 1.8 * r);
}

void sky() {
	float y = EYEDIR.y;
	vec3 dir = normalize(EYEDIR);

	// 1. Sky & Ground Gradient
	vec3 sky_base = mix(sky_horizon_color, sky_top_color, clamp(y * 1.8, 0.0, 1.0));
	vec3 ground_base = mix(ground_horizon_color, ground_bottom_color, clamp(-y * 2.5, 0.0, 1.0));
	vec3 col = y > 0.0 ? sky_base : ground_base;

	// 2. Sun & Sun Glow
	vec3 sun_dir = normalize(LIGHT0_DIRECTION);
	float sun_dot = max(dot(dir, sun_dir), 0.0);
	if (sun_dot > 0.0 && y > -0.05) {
		float sun_disk = smoothstep(1.0 - sun_disk_size * 0.005, 1.0, sun_dot);
		float sun_halo = pow(sun_dot, 8.0) * sun_halo_size;
		col += sun_color * (sun_disk * 2.0 + sun_halo);
	}

	// 3. Clouds (Mapped to curved sky dome so they are clearly visible in isometric / horizon view)
	if (y > 0.005) {
		// Spherical projection that keeps cloud scale natural towards horizon
		float proj_height = max(y, 0.04);
		vec2 base_uv = (dir.xz / proj_height) * 0.08;
		vec2 wind = normalize(wind_direction);

		// LAYER 1: Big fluffy drifting cumulus clouds
		vec2 uv1 = base_uv * cloud_scale + wind * (TIME * cloud_speed);
		float n1 = cloud_noise(uv1);

		// Distinct cartoon/painterly cloud edges
		float coverage = 1.0 - cloud_coverage;
		float cloud1_density = smoothstep(coverage - 0.05, coverage + 0.15, n1);

		// LAYER 2: Higher, smaller wisps moving at different speed for parallax depth
		vec2 uv2 = base_uv * cloud_layer2_scale + wind * (TIME * cloud_layer2_speed) + vec2(13.4, 7.1);
		float n2 = fbm(uv2);
		float cloud2_density = smoothstep(0.55, 0.75, n2) * 0.45;

		float total_cloud = clamp(cloud1_density + cloud2_density, 0.0, 1.0);

		if (total_cloud > 0.005) {
			// Fake directional self-shading (top/sun side is bright, bottom/back side is in shadow)
			float shade_offset = fbm(uv1 + sun_dir.xz * 0.1);
			float light_factor = smoothstep(0.3, 0.7, shade_offset);
			vec3 c = mix(cloud_color_shadow, cloud_color_sun, light_factor);

			// Warm sun rim lighting when facing the sun
			float rim = pow(sun_dot, 3.0) * 0.75;
			c = mix(c, cloud_rim_color, rim);

			// Softly blend at the absolute horizon so clouds don't pop abruptly
			float horizon_fade = smoothstep(0.005, 0.05, y);
			col = mix(col, c, total_cloud * horizon_fade);
		}
	}

	// Ám màu rồi tối đi (giữ lại chút sáng để vẫn thấy mây / chân trời).
	col = mix(col, col * sky_tint.rgb, clamp(sky_dim * 1.5, 0.0, 1.0));
	col *= 1.0 - sky_dim * 0.8;
	COLOR = col;
}
