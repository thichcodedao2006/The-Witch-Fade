@tool
extends EditorScript
## Chạy 1 lần: mở levels/level1/wood.tscn → mở file này trong Script Editor → File > Run (Ctrl+Shift+X).
## Chụp ảnh nhìn thẳng từ trên xuống (orthographic) để làm NỀN VẼ ĐÈ, và in ra world_rect.
## SubViewport chỉ sống trong lúc chạy script rồi bị xoá, trong game không có camera phụ.

const PIXELS_PER_METER := 8        # độ nét ảnh tham chiếu (8 px = 1 m)
const PADDING_M := 4.0             # chừa lề quanh map (m)
const OUT_PATH := "res://assets/ui/Man_01_HUD/02_Minimap/ref_wood_topdown.png"

func _run() -> void:
	print("[Minimap] Bắt đầu...")
	var root := EditorInterface.get_edited_scene_root() as Node3D
	if root == null:
		push_error("[Minimap] Hãy mở scene level (gốc là Node3D) trước khi chạy.")
		return
	print("[Minimap] Scene: ", root.name)

	var rect := _grid_bounds(root)
	if rect.size == Vector2.ZERO:
		push_error("[Minimap] Không tìm thấy GridMap nào có ô.")
		return
	rect = rect.grow(PADDING_M)
	rect.position = rect.position.floor()
	rect.size = rect.size.ceil()
	print("[Minimap] Vùng map: ", rect)

	var sv := SubViewport.new()
	sv.size = Vector2i(rect.size * PIXELS_PER_METER)
	sv.world_3d = root.get_world_3d()
	sv.render_target_update_mode = SubViewport.UPDATE_ALWAYS

	var c := rect.get_center()

	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.keep_aspect = Camera3D.KEEP_HEIGHT
	cam.size = rect.size.y
	cam.near = 0.1
	cam.far = 500.0
	# Đặt transform TRƯỚC khi vào tree: camera đọc transform ngay lúc vào tree,
	# còn đổi transform sau đó thì phải đợi frame sau mới có tác dụng.
	cam.transform = Transform3D(Basis.IDENTITY, Vector3(c.x, 200.0, c.y)) \
		.looking_at(Vector3(c.x, 0.0, c.y), Vector3.FORWARD)   # mép trên ảnh = Bắc (-Z)

	# Nền trơn thay cho bầu trời (sky trong camera ortho bị méo thành vệt như bạn thấy)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.1, 0.1, 0.1)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color.WHITE
	env.ambient_light_energy = 0.6
	cam.environment = env

	sv.add_child(cam)
	EditorInterface.get_base_control().add_child(sv)
	cam.current = true
	cam.force_update_transform()   # chắc ăn: ép cập nhật vị trí ngay

	# KHÔNG dùng await: EditorScript bị giải phóng ngay khi _run() kết thúc.
	# Ép vẽ đồng bộ 2 lần để SubViewport chắc chắn đã có hình.
	RenderingServer.force_draw(false)
	RenderingServer.force_draw(false)

	var img := sv.get_texture().get_image()
	sv.queue_free()
	if img == null or img.is_empty():
		push_error("[Minimap] Ảnh trống, chưa render được.")
		return

	var err := img.save_png(ProjectSettings.globalize_path(OUT_PATH))
	if err != OK:
		push_error("[Minimap] Lưu ảnh thất bại: %s" % error_string(err))
		return
	print("[Minimap] Đã lưu: ", OUT_PATH, "  (", img.get_size(), " px)")
	print("[Minimap] world_rect = Rect2(%d, %d, %d, %d)" % [rect.position.x, rect.position.y, rect.size.x, rect.size.y])
	EditorInterface.get_resource_filesystem().scan()

## Lấy biên X/Z của mọi ô đã dùng trong các GridMap của level
func _grid_bounds(root: Node) -> Rect2:
	var lo := Vector2(INF, INF)
	var hi := Vector2(-INF, -INF)
	for n in root.find_children("*", "GridMap", true, false):
		var gm := n as GridMap
		for cell in gm.get_used_cells():
			var p := gm.to_global(gm.map_to_local(cell))
			lo = lo.min(Vector2(p.x, p.z))
			hi = hi.max(Vector2(p.x, p.z))
	if lo.x == INF:
		return Rect2()
	return Rect2(lo, hi - lo)
