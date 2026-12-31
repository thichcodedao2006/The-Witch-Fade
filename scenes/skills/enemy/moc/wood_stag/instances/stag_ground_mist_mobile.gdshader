shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

// Bản cho điện thoại của stag_ground_mist.gdshader: cùng công thức, chỉ khác là đọc nhiễu từ ảnh. Sửa thì sửa cả hai file.
// Sương mỏng GĐ3 của Mộc Hươu (StagStormSky): một lớp mặt phẳng nằm ngang bám theo người chơi.
// Noise theo tọa độ thế giới (domain warp → vệt sương mềm, chỗ dày chỗ mỏng) nên mặt phẳng dời theo người chơi
// mà sương không trượt. Mép mờ theo hình tròn (không lộ cạnh), mỏng hơn ngay quanh người chơi để vẫn nhìn rõ.

uniform float density : hint_range(0.0, 1.0) = 0.0;
/// Độ đục tối đa của lớp này.
uniform float opacity = 0.4;
uniform vec3 mist_color : source_color = vec3(0.30, 0.22, 0.42);
/// Màu khi sét lóe (cộng theo flash).
uniform vec3 flash_color : source_color = vec3(0.78, 0.66, 1.0);
uniform float flash = 0.0;
/// Số ô noise mỗi mét (nhỏ = vệt sương to).
uniform float mist_scale = 0.11;
uniform vec2 wind = vec2(0.05, 0.025);
uniform float seed = 0.0;
uniform vec3 center = vec3(0.0);
/// Bán kính (m): sương mờ dần tới 0 ở outer_m; trong inner_m chỉ còn inner_alpha.
uniform float outer_m = 18.0;
uniform float inner_m = 3.0;
uniform float inner_alpha = 0.45;

varying vec3 wp;

// Nhiễu dựng sẵn, lát kín, 16 ô nhiễu mỗi cạnh (StagStormSky.noise_texture). Bản gốc tính 64 lần sin cho mỗi điểm ảnh của mỗi
// lớp: trên Samsung A51 riêng sương đã mất khoảng 25 ms mỗi khung.
uniform sampler2D noise_tex : filter_linear, repeat_enable;
const float NOISE_CELLS = 16.0;

float fbm(vec2 p) {
	return texture(noise_tex, p / NOISE_CELLS).r;
}

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = wp.xz * mist_scale + vec2(seed * 7.3, seed * 3.1);
	vec2 t = wind * TIME;
	// domain warp: vệt sương uốn lượn thay vì đốm tròn
	vec2 q = vec2(fbm(p + t * 0.6), fbm(p + vec2(5.2, 1.3) - t * 0.4));
	float n = fbm(p * 1.3 + q * 1.6 + t);
	float m = smoothstep(0.32, 0.78, n);
	m *= 0.65 + 0.35 * fbm(p * 3.1 - t * 1.7);            // gợn nhỏ, mỏng / dày xen kẽ
	float d = distance(wp.xz, center.xz);
	float radial = 1.0 - smoothstep(outer_m * 0.55, outer_m, d);
	radial *= mix(inner_alpha, 1.0, smoothstep(inner_m * 0.4, inner_m, d));
	ALBEDO = mix(mist_color, flash_color, clamp(flash, 0.0, 1.0) * 0.7);
	ALPHA = clamp(m * radial * opacity * density, 0.0, 1.0);
}
