extends SceneTree
# Chạy: godot --headless --path . -s res://scripts/tests/palette_sheet_check.gd -- res://…/layout.json [layout.json…]
# Không truyền layout nào thì kiểm tra mọi layout.json dưới assets/characters và assets/monsters.
# Thêm only=<chữ> để chỉ kiểm tra sheet có chữ đó trong tên (chia ra chạy song song cho nhanh), vd. only=phase2.
# Dựng lại màu từ ảnh 8-bit + bảng màu rồi so với sheet gốc: 30 khung rải đều mỗi sheet.
const FRAMES := 30
## Điểm ảnh coi là lệch khi một kênh màu sai quá chừng này (0..255).
const TOLERANCE := 24

var _fails := 0
var _only := ""


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, msg: String) -> void:
	if ok:
		print("PASS ", msg)
	else:
		_fails += 1
		print("FAIL ", msg)


func _run() -> void:
	var layouts: Array[String] = []
	for a in OS.get_cmdline_user_args():
		if a.ends_with("layout.json"):
			layouts.append(a)
		elif a.begins_with("only="):
			_only = a.trim_prefix("only=")
	if layouts.is_empty():
		for root_dir: String in ["res://assets/characters", "res://assets/monsters"]:
			_find(root_dir, layouts)
	_check(not layouts.is_empty(), "có layout.json để kiểm tra")
	for path in layouts:
		_check_layout(path)
	print("RESULT fails=", _fails)
	quit(1 if _fails > 0 else 0)


func _find(dir: String, out: Array[String]) -> void:
	for sub in DirAccess.get_directories_at(dir):
		_find(dir.path_join(sub), out)
	if FileAccess.file_exists(dir.path_join("layout.json")):
		out.append(dir.path_join("layout.json"))


func _check_layout(path: String) -> void:
	if not FileAccess.file_exists(path):
		_check(false, "không có " + path)
		return
	var layout: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
	var info: Dictionary = layout["_palette"]
	var pal_tex := load(info.path) as Texture2D
	_check(pal_tex != null and pal_tex.get_width() == 256, "%s rộng 256 ô" % info.path.get_file())
	if pal_tex == null:
		return
	var pal := pal_tex.get_image()
	pal.convert(Image.FORMAT_RGBA8)
	for dst: String in layout:
		# Godot coi "" in "abc" là sai, nên không có only= thì phải bỏ hẳn điều kiện này (trước đây vì thế mà không sheet nào được so).
		if dst != "_palette" and (_only.is_empty() or _only in dst):
			_check_sheet(path.get_base_dir().path_join(dst), layout[dst], pal, int(info.colors[int(layout[dst].row)]))


func _check_sheet(dst: String, s: Dictionary, pal: Image, colors: int) -> void:
	var tex := load(dst) as Texture2D
	var src_img := Image.load_from_file(ProjectSettings.globalize_path(s.src))
	if tex == null or src_img == null:
		_check(false, "không nạp được %s hoặc sheet gốc" % dst)
		return
	var idx_img := tex.get_image()
	src_img.convert(Image.FORMAT_RGBA8)
	var name := dst.get_file()
	_check(idx_img.get_format() == Image.FORMAT_L8 and not idx_img.has_mipmaps(), "%s phải là L8, không mipmap" % name)
	var src_cell := Vector2i(int(s.src_cell[0]), int(s.src_cell[1]))
	var cell := Vector2i(int(s.cell[0]), int(s.cell[1]))
	var origin := Vector2i(int(s.origin[0]), int(s.origin[1]))
	var grid := src_img.get_size() / src_cell
	_check(grid == idx_img.get_size() / cell and idx_img.get_size() % cell == Vector2i.ZERO, "%s giữ nguyên số cột, hàng %s" % [name, grid])
	var want := Vector2(origin) + Vector2(cell) * 0.5 - Vector2(src_cell) * 0.5
	_check(Vector2(s.offset_delta[0], s.offset_delta[1]).is_equal_approx(Vector2(want.x, -want.y)), "%s offset_delta khớp chỗ cắt" % name)

	var pal_bytes := pal.get_region(Rect2i(0, int(s.row), 256, 1)).get_data()
	var opaque := 0
	var diff := 0
	var cells := grid.x * grid.y
	var step := maxi(1, cells / FRAMES)
	for c in range(0, cells, step):
		var at := Vector2i(c % grid.x, c / grid.x)
		var src_frame := src_img.get_region(Rect2i(at * src_cell, src_cell))
		if not Rect2i(origin, cell).encloses(src_frame.get_used_rect()):
			diff += _opaque_outside(src_frame, Rect2i(origin, cell))
		var a := src_frame.get_region(Rect2i(origin, cell)).get_data()
		var b := idx_img.get_region(Rect2i(at * cell, cell)).get_data()
		for i in b.size():
			var solid := a[i * 4 + 3] >= 128
			if not solid:
				if b[i] != 0:
					diff += 1
				continue
			opaque += 1
			var p := b[i] * 4
			if b[i] == 0 or absi(a[i * 4] - pal_bytes[p]) > TOLERANCE or absi(a[i * 4 + 1] - pal_bytes[p + 1]) > TOLERANCE \
					or absi(a[i * 4 + 2] - pal_bytes[p + 2]) > TOLERANCE:
				diff += 1
	var ratio := float(diff) / maxf(1.0, opaque)
	var max_ratio := 0.0 if colors <= 255 else 0.005
	_check(opaque > 0 and ratio <= max_ratio, "%s lệch %.3f%% (%d màu)" % [name, ratio * 100.0, colors])


func _opaque_outside(frame: Image, keep: Rect2i) -> int:
	var n := 0
	for y in frame.get_height():
		for x in frame.get_width():
			if not keep.has_point(Vector2i(x, y)) and frame.get_pixel(x, y).a8 >= 128:
				n += 1
	return n
