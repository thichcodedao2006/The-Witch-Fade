// res://shaders/silhouette.gdshader
// Lượt vẽ thứ hai (Next Pass) của sprite nhân vật: khi bị vật đặc che,
// phần bị che hiện thành hình nhân vật ám màu, hơi trong suốt, kèm viền sáng.
// Gắn vào ô Next Pass của material hit_flash; Sprite Texture = cùng spritesheet với hit_flash.
shader_type spatial;
render_mode unshaded, depth_test_disabled, cull_disabled, shadows_disabled;

uniform sampler2D sprite_texture : source_color, filter_nearest;
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest;

group_uniforms Mau_khi_bi_che;
// Màu ám lên nhân vật khi bị che.
uniform vec4 silhouette_color : source_color = vec4(0.45, 0.85, 1.0, 1.0);
// 0 = hiện nguyên màu nhân vật, 1 = chỉ một màu phẳng (silhouette cổ điển).
uniform float tint_amount : hint_range(0.0, 1.0) = 0.35;
// Độ đậm của nhân vật khi bị che (1 = đậm như bình thường).
uniform float occluded_alpha : hint_range(0.0, 1.0) = 0.7;

group_uniforms Vien;
uniform bool outline_enabled = true;
uniform vec4 outline_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);
// Độ dày viền tính bằng pixel của spritesheet.
uniform float outline_px = 1.0;

group_uniforms Do_sau;
// Vật cản phải gần camera hơn nhân vật ít nhất khoảng này (mét) mới tính là che.
uniform float depth_bias = 0.05;

group_uniforms;

void vertex() {
	// Billboard giữ scale — GIỐNG HỆT khối vertex() của hit_flash, để hai lượt trùng khít.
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

	// Ngoài hình nhân vật: bỏ, trừ khi là pixel viền nằm sát hình
	bool is_outline = false;
	if (tex.a < 0.5) {
		if (!outline_enabled) {
			discard;
		}
		vec2 px = outline_px / vec2(textureSize(sprite_texture, 0));
		float n = texture(sprite_texture, UV + vec2(px.x, 0.0)).a
			+ texture(sprite_texture, UV - vec2(px.x, 0.0)).a
			+ texture(sprite_texture, UV + vec2(0.0, px.y)).a
			+ texture(sprite_texture, UV - vec2(0.0, px.y)).a;
		if (n < 0.5) {
			discard;
		}
		is_outline = true;
	}

	// Khoảng cách từ camera tới vật gần nhất đã vẽ tại pixel này (mét).
	// Đổi về khoảng cách thật nên đúng với mọi phiên bản Godot (có hoặc không đảo ngược độ sâu).
	float depth = texture(depth_tex, SCREEN_UV).r;
	vec4 view = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, depth, 1.0);
	float scene_dist = -view.z / view.w;

	// Khoảng cách từ camera tới chính pixel nhân vật (mét)
	float self_dist = -VERTEX.z;

	if (scene_dist > self_dist - depth_bias) {
		discard;                                     // không có gì che: để lượt 1 hiện bình thường
	}

	if (is_outline) {
		ALBEDO = outline_color.rgb;
		ALPHA = outline_color.a;
	} else {
		ALBEDO = mix(tex.rgb, silhouette_color.rgb, tint_amount);
		ALPHA = occluded_alpha;
	}
}