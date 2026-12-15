shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;

// Dải báo trên đất của Ong chúa, lát bằng tile sprite của artifact (fx_telegraph_line_tile,
// fx_fan_warn_*, fx_formation_tile). PlaneMesh 1×1 scale theo kích thước thật (m) = size.
// Sheet: các frame nằm ngang; tile lặp dọc chiều dài, mỗi tile lệch pha 1 frame (nhấp nháy chạy).

uniform sampler2D tile_tex : source_color, filter_nearest, repeat_disable;
uniform int frames = 1;
uniform float fps = 0.0;
uniform vec2 size = vec2(4.0, 1.0);     // dài × rộng (m)
uniform vec2 tile_m = vec2(1.0, 1.0);   // kích thước 1 tile (m); tile_m.y <= 0: kéo hết bề rộng
uniform bool tip_frame = false;         // fan warn: frame cuối là đầu tia, chỉ vẽ ở tile cuối
uniform float reveal = 1.0;             // 0 → 1: phần dải đã mọc ra (tính từ gốc)
uniform float progress = 0.0;           // 0 → 1: lớp đậm chạy từ gốc tới cuối
uniform float base_alpha = 0.55;
uniform float flash = 0.0;              // 1 = trắng (nháy trước va chạm)

void fragment() {
	float x = UV.x * size.x;
	if (x > reveal * size.x) discard;
	float vis_len = reveal * size.x;
	float tx = x / tile_m.x;
	float u = fract(tx);
	float v = tile_m.y > 0.0 ? fract(UV.y * size.y / tile_m.y) : UV.y;
	int body_frames = tip_frame ? frames - 1 : frames;
	int f = (int(floor(TIME * fps)) + int(floor(tx))) % max(body_frames, 1);
	if (tip_frame && x > vis_len - tile_m.x) {
		f = frames - 1;
		u = 1.0 - (vis_len - x) / tile_m.x;
	}
	vec4 c = texture(tile_tex, vec2((float(f) + u) / float(frames), v));
	if (c.a < 0.01) discard;
	float a = UV.x <= progress ? 1.0 : base_alpha;
	ALBEDO = mix(c.rgb, vec3(1.0), flash);
	ALPHA = c.a * a;
}
