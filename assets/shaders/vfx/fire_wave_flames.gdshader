// Các ngọn lửa đứng cưỡi trên sóng lửa (FireWave). Cả vòng là một lưới, vẽ một lần;
// vị trí, quay về camera và đổi khung đều làm ở đây nên CPU không phải tính từng ngọn.
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;

uniform sampler2D sheet : source_color, filter_nearest;
uniform float radius = 1.5;
// Anim "loop" trong HOA-03_pillar_sheet.png: ô đầu ở (4, 80), mỗi ô 40×72, cách nhau 44 px, 8 khung.
uniform vec2 first_cell = vec2(4.0, 80.0);
uniform vec2 cell = vec2(40.0, 72.0);
uniform float cell_step = 44.0;
uniform int frame_count = 8;
uniform float fps = 14.0;
// Mét trên mỗi điểm ảnh.
uniform float pixel_size = 0.0375;

void vertex() {
	// VERTEX: hướng đơn vị từ tâm. UV.x: số thứ tự ngọn. UV2: góc của ô (x -0,5..0,5; y 0..1).
	int id = int(UV.x + 0.5);
	float f = float((int(TIME * fps) + id * 3) % frame_count);
	float side = id % 2 == 0 ? UV2.x : -UV2.x;
	UV = (first_cell + vec2(f * cell_step, 0.0) + vec2(side + 0.5, 1.0 - UV2.y) * cell) / vec2(textureSize(sheet, 0));
	// Chân lửa ở hàng 68 của ô 72 px.
	VERTEX = VERTEX * radius
		+ INV_VIEW_MATRIX[0].xyz * UV2.x * cell.x * pixel_size
		+ INV_VIEW_MATRIX[1].xyz * (UV2.y * cell.y - 4.0) * pixel_size;
}

void fragment() {
	vec4 tex = texture(sheet, UV);
	if (tex.a < 0.5) {
		discard;
	}
	ALBEDO = tex.rgb;
}
