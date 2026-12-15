shader_type spatial;
render_mode unshaded, cull_back;

// Mặt bức tranh ghép trượt trên vách hang (Mộc Hươu).
// cell_tile[i] = id mảnh nằm ở ô i (đánh số theo hàng), -1 = ô trống. Mảnh id lấy vùng (id % grid, id / grid) của ảnh.
// Controller (CaveDoorPuzzleController) ghi cell_tile mỗi lần trượt và tween glow khi giải xong.

uniform sampler2D picture : source_color, filter_linear_mipmap, repeat_disable;
// Mảng uniform không có giá trị mặc định: bên tạo material (tool dựng hang / controller) phải gán.
uniform int cell_tile[9];
uniform int grid_size : hint_range(2, 3) = 3;
uniform vec4 empty_color : source_color = vec4(0.05, 0.07, 0.07, 1.0);
uniform vec4 gap_color : source_color = vec4(0.03, 0.04, 0.04, 1.0);
uniform float gap_width : hint_range(0.0, 0.05, 0.001) = 0.012;
uniform float brightness : hint_range(0.0, 2.0, 0.01) = 0.82;
uniform float glow : hint_range(0.0, 3.0, 0.01) = 0.0;
uniform vec4 glow_color : source_color = vec4(0.55, 1.0, 0.82, 1.0);

void fragment() {
	float g = float(grid_size);
	vec2 grid_uv = UV * g;
	vec2 cell = clamp(floor(grid_uv), vec2(0.0), vec2(g - 1.0));
	vec2 local = grid_uv - cell;
	int idx = int(cell.y) * grid_size + int(cell.x);
	int tile = cell_tile[idx];

	vec3 col;
	if (tile < 0) {
		// Ô trống: lõm tối, viền trong sáng nhẹ cho có chiều sâu.
		float edge = min(min(local.x, 1.0 - local.x), min(local.y, 1.0 - local.y));
		col = empty_color.rgb * (0.6 + 0.4 * smoothstep(0.0, 0.18, edge));
	} else {
		vec2 tile_origin = vec2(float(tile % grid_size), float(tile / grid_size));
		vec2 tex_uv = (tile_origin + local) / g;
		// textureGrad theo đạo hàm của UV liên tục để không lộ viền mipmap ở mép mảnh.
		col = textureGrad(picture, tex_uv, dFdx(UV), dFdy(UV)).rgb;
	}

	float edge_dist = min(min(local.x, 1.0 - local.x), min(local.y, 1.0 - local.y)) / g;
	float gap = 1.0 - smoothstep(gap_width * 0.5, gap_width, edge_dist);
	col = mix(col, gap_color.rgb, gap * (tile < 0 ? 0.0 : 1.0));

	ALBEDO = col * brightness + glow_color.rgb * glow * 0.35;
}
