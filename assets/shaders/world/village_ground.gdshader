// Nền đá phiến của làng, lối đi trong Mộc Thành và đường nối hai làng (vật liệu trong assets/meshes/village_ground).
// Hoa văn ghép theo toạ độ thế giới, mảng 8 × 8 m nối liền bốn phía, nên không lộ đường nối giữa các ô.
// Mép nền: đọc bản đồ ô (cell_map) rồi giữ hoặc bỏ nguyên viên đá, phần còn lại là đất lấn ra đất xung quanh.
// Đường: vẽ theo mặt nạ route_map nên uốn cong tự do, không theo ô vuông.
// Ảnh và bản đồ do tools/wood_map/village_ground.py tạo; sơn thêm ô nền trong Editor thì chạy lại công cụ đó.
// UV2.x của mesh: 1 = ô nền lát đá, 0 = ô đường.
shader_type spatial;

uniform sampler2D stone_color : source_color, filter_linear_mipmap_anisotropic, repeat_enable; // a = chỗ có viên đá
uniform sampler2D stone_data : filter_nearest, repeat_enable;   // rg = lệch tới tâm viên, b = bán kính + ngẫu nhiên, a = nhiễu
uniform sampler2D pebble_color : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D pebble_id : filter_nearest, repeat_enable;    // số ngẫu nhiên của từng viên sỏi, 0 = không có
uniform sampler2D route_map : filter_linear, repeat_disable;    // r = độ sâu vào lòng đường, g = mức lát đá, b = lệch ngang so với tim
uniform sampler2D cell_map : filter_nearest, repeat_disable;    // mỗi điểm ảnh một ô 2 m, sáng = ô nền lát đá
uniform sampler2D around : source_color, filter_nearest_mipmap, repeat_disable; // mặt đất xung quanh: cát hoặc cỏ

uniform vec3 soil_dark : source_color = vec3(0.482, 0.408, 0.337);
uniform vec3 soil_mid : source_color = vec3(0.529, 0.455, 0.384);
uniform vec3 soil_light : source_color = vec3(0.580, 0.502, 0.427);
/// Hệ số nhân lên màu cát: rìa đường bị giẫm nhẹ, lòng đường nện chặt. Hơi xanh vì nắng trong game đã ngả cam.
uniform vec3 trail_edge = vec3(0.82, 0.83, 0.87);
uniform vec3 trail_core = vec3(0.62, 0.66, 0.74);
/// Sáng tối theo mảng lớn, để hoa văn đỡ lặp.
uniform float patchiness = 0.16;
/// Góc ô giáp đất ngoài nền hạ xuống chừng này (m), để mép nền không thành gờ.
uniform float edge_drop = 0.038;

const float PX = 64.0;                              // điểm ảnh mỗi mét
const float TILE = 8.0;                             // cỡ mảng hoa văn (m)
const float OFFSET_SCALE = 115.0;                   // stone_data.rg: 115 nấc = 1 m
const vec4 ROUTE = vec4(200.0, 128.0, 168.0, 64.0); // route_map phủ x, z, rộng, dài (m)
const ivec2 CELL_ORIGIN = ivec2(72, 36);            // ô ứng với điểm ảnh (0, 0) của cell_map

varying vec2 v_world;
varying vec2 v_local;           // vị trí trong ô, -1..1 m, theo hướng thế giới
varying flat float v_cells;     // 9 bit: ô nào trong 3 × 3 ô quanh đây là nền
varying flat float v_paved;

bool paved_cell(ivec2 c) {
	ivec2 p = c - CELL_ORIGIN;
	ivec2 size = textureSize(cell_map, 0);
	if (p.x < 0 || p.y < 0 || p.x >= size.x || p.y >= size.y) { return false; }
	return texelFetch(cell_map, p, 0).r > 0.5;
}

void vertex() {
	vec3 world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec2 centre = MODEL_MATRIX[3].xz;
	v_world = world.xz;
	v_local = world.xz - centre;
	v_paved = UV2.x;
	int cells = 0;
	if (UV2.x > 0.5) {
		ivec2 cell = ivec2(floor(centre * 0.5));
		for (int z = -1; z <= 1; z++) {
			for (int x = -1; x <= 1; x++) {
				if ((x == 0 && z == 0) || paved_cell(cell + ivec2(x, z))) { cells |= 1 << ((z + 1) * 3 + x + 1); }
			}
		}
		if (VERTEX.y > 0.01) {
			int sx = v_local.x > 0.0 ? 1 : -1;
			int sz = v_local.y > 0.0 ? 1 : -1;
			int need = (1 << (4 + sx)) | (1 << (4 + sz * 3)) | (1 << (4 + sx + sz * 3));
			if ((cells & need) != need) { VERTEX.y -= edge_drop; }
		}
	}
	v_cells = float(cells);
}

bool has(int cells, ivec2 q) {
	if (abs(q.x) > 1 || abs(q.y) > 1) { return true; }
	return ((cells >> ((q.y + 1) * 3 + q.x + 1)) & 1) == 1;
}

// Khoảng cách (m) từ p vào sâu trong nền, tối đa 1, góc bo tròn. Âm = ngoài nền.
float paving_depth(int cells, vec2 p) {
	ivec2 q = clamp(ivec2(floor((p + 1.0) * 0.5)), ivec2(-1), ivec2(1));
	if (!has(cells, q)) { return -1.0; }
	vec2 l = p - 2.0 * vec2(q);
	bool w = has(cells, q + ivec2(-1, 0));
	bool e = has(cells, q + ivec2(1, 0));
	bool n = has(cells, q + ivec2(0, -1));
	bool s = has(cells, q + ivec2(0, 1));
	float dx = min(w ? 9.0 : l.x + 1.0, e ? 9.0 : 1.0 - l.x);
	float dy = min(n ? 9.0 : l.y + 1.0, s ? 9.0 : 1.0 - l.y);
	float d = 1.0 - length(max(vec2(1.0 - dx, 1.0 - dy), vec2(0.0)));
	if (n && w && !has(cells, q + ivec2(-1, -1))) { d = min(d, length(l - vec2(-1.0, -1.0))); }
	if (n && e && !has(cells, q + ivec2(1, -1))) { d = min(d, length(l - vec2(1.0, -1.0))); }
	if (s && w && !has(cells, q + ivec2(-1, 1))) { d = min(d, length(l - vec2(-1.0, 1.0))); }
	if (s && e && !has(cells, q + ivec2(1, 1))) { d = min(d, length(l - vec2(1.0, 1.0))); }
	return d;
}

vec3 soil(float n) {
	return n > 0.60 ? soil_light : (n < 0.36 ? soil_dark : soil_mid);
}

vec2 stone_offset(vec4 data) {
	return round((data.rg * 255.0 - 128.0) / OFFSET_SCALE * PX) / PX;
}

// x = sâu vào lòng đường (m), y = mức lát đá, z = lệch ngang so với tim đường (m)
vec3 route(vec2 world) {
	vec2 uv = (world - ROUTE.xy) / ROUTE.zw;
	if (uv.x < 0.0 || uv.y < 0.0 || uv.x > 1.0 || uv.y > 1.0) { return vec3(-2.0, 0.0, 4.0); }
	vec3 m = textureLod(route_map, uv, 0.0).rgb;
	return vec3((m.r - 0.5) * 4.0, m.g, (m.b - 0.5) * 8.0);
}

// Điểm ảnh px có nằm trên viên đá phiến còn lại của mặt đường không. Xét theo tâm viên nên viên luôn trọn vẹn.
bool road_stone(vec2 px) {
	vec2 uv = px / (PX * TILE);
	if (textureLod(stone_color, uv, 0.0).a < 0.5) { return false; }
	vec4 data = textureLod(stone_data, uv, 0.0);
	vec3 m = route(px / PX + stone_offset(data));
	float id = fract(floor(data.b * 255.0 + 0.5) * 0.61803 + 0.17);
	float amount = m.y * mix(0.55, 1.0, smoothstep(0.1, 1.0, m.x));
	return m.x > 0.12 + 0.45 * fract(id * 7.31) && id < amount;
}

bool pebble(vec2 px, float amount) {
	float id = textureLod(pebble_id, px / (PX * TILE), 0.0).r;
	return id > 0.002 && id < amount;
}

vec3 road(vec3 ground, vec2 px, float n1, vec3 stone, vec2 uv, vec2 dx, vec2 dy) {
	vec2 world = px / PX;
	vec3 m = route(world);
	if (m.x < -0.9) { return ground; }
	float n2 = textureLod(stone_data, world / TILE * 0.43 + 0.31, 0.0).a;
	float depth = m.x + (n1 - 0.5) * 1.3 + (n2 - 0.5) * 0.8;
	// Hai vệt bánh xe đứt quãng, ở giữa còn sót vệt cát.
	bool rut = abs(abs(m.z + (n2 - 0.5) * 0.9 + (n1 - 0.5) * 0.35) - 0.78) < 0.16 + (n1 - 0.5) * 0.45 && n2 > 0.40;
	bool ridge = abs(m.z + (n1 - 0.5) * 1.2) < 0.26 + (n2 - 0.5) * 0.5 && n2 > 0.50;
	vec3 col = ground;
	if (depth > 0.0) { col = ground * trail_edge; }
	if (depth > 0.50 && !ridge) { col = ground * trail_core * (n1 > 0.60 ? 1.10 : (n1 < 0.38 ? 0.92 : 1.0)); }
	if (depth > 0.62 && rut) { col = ground * trail_core * 0.86; }
	col = mix(col, soil(n1), smoothstep(0.55, 0.95, m.y) * step(0.30, depth) * 0.8);
	// Sỏi dạt ra hai lề, lòng đường chỉ còn lác đác.
	float amount = 0.34 * smoothstep(-0.55, 0.15, m.x) * (1.0 - smoothstep(0.35, 1.1, m.x)) + 0.07 * step(0.2, m.x);
	if (pebble(px, amount)) { col = textureGrad(pebble_color, uv, dx, dy).rgb; }
	else if (pebble(px - vec2(1.0, 2.0), amount)) { col *= 0.74; }
	if (road_stone(px)) {
		// Quãng đá thưa thì cát lùa phủ một phần viên.
		return n2 > mix(0.70, 1.1, smoothstep(0.2, 0.8, m.y)) ? col : stone;
	}
	if (road_stone(px - vec2(1.0, 2.0)) || road_stone(px - vec2(0.0, 1.0))) { col *= 0.66; }
	return col;
}

void fragment() {
	vec2 uv = v_world / TILE;
	vec2 dx = dFdx(uv);             // lấy trước khi rẽ nhánh, trong nhánh không tính được
	vec2 dy = dFdy(uv);
	int cells = int(v_cells + 0.5);
	vec3 col;
	bool bare = false;              // còn nguyên mặt đất xung quanh
	if (cells == 511) {             // giữa nền: phần lớn màn hình trong làng, nên chỉ đọc hai ảnh
		col = textureGrad(stone_color, uv, dx, dy).rgb;
	} else {
		vec2 px = floor(v_world * PX) + 0.5;
		vec4 data = textureLod(stone_data, uv, 0.0);
		vec4 stone = textureGrad(stone_color, uv, dx, dy);
		bool done = false;
		if (v_paved > 0.5) {
			vec2 p = v_local + (px / PX - v_world);     // bám theo điểm ảnh
			float centre_depth = paving_depth(cells, p + stone_offset(data));
			bool keep = centre_depth >= 0.999 || centre_depth > data.b;
			float depth = paving_depth(cells, p) - (0.05 + data.a * 0.70);
			if (keep && stone.a > 0.5) {
				col = stone.rgb;
				done = true;
			} else if (depth > 0.0 && (keep || route(px / PX).x < 0.2)) {
				col = keep ? stone.rgb : soil(data.a);
				if (depth < 0.03) { col *= 0.72; }
				done = true;
			}
		}
		if (!done) {
			vec3 ground = textureGrad(around, v_local * 0.5 + 0.5, dx * TILE * 0.5, dy * TILE * 0.5).rgb;
			col = road(ground, px, data.a, stone.rgb, uv, dx, dy);
			bare = distance(col, ground) < 0.0001;
		}
	}
	if (!bare) { col *= 1.0 + (textureLod(stone_data, uv * 0.21, 0.0).a - 0.5) * patchiness; }
	ALBEDO = col;
	ROUGHNESS = 1.0;
	SPECULAR = 0.1;
}
