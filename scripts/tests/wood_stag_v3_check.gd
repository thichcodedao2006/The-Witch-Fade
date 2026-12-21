extends SceneTree
# Chạy: godot --headless --path . -s res://scripts/tests/wood_stag_v3_check.gd
# Kiểm tra bộ animation v3 của Mộc Hươu (sheet 8-bit + bảng màu): đủ animation, đúng track, đúng kích thước,
# và mọi animation mà code boss gọi đều có ở giai đoạn dùng tới nó.
const DIR := "res://assets/monsters/moc/wood_stag/"
## Số animation = số bộ × 8 hướng.
const WANT := {1: 64, 2: 72, 3: 80}
const CELL := {1: 384, 2: 384, 3: 448}
const FEET_OFFSET := {1: Vector2(0, 162), 2: Vector2(0, 162), 3: Vector2(0, 194)}
const TRACKS := ["texture", "hframes", "vframes", "frame", "offset"]
const DATA := "res://resources/enemy/moc/wood_stag.tres"
const DIRS := ["down", "down_left", "down_right", "left", "right", "up", "up_left", "up_right"]
const MAX_MB := 180.0

var _fails := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, msg: String) -> void:
	if ok:
		print("PASS ", msg)
	else:
		_fails += 1
		print("FAIL ", msg)


func _run() -> void:
	var layout := {}
	if FileAccess.file_exists(DIR + "spritesheets_v3/layout.json"):
		layout = JSON.parse_string(FileAccess.get_file_as_string(DIR + "spritesheets_v3/layout.json"))
	_check(layout.size() == 28, "layout có 27 sheet + bảng màu (%d)" % layout.size())
	var libs := {}
	var textures := {}
	for p: int in WANT:
		var path := DIR + "animations/wood_stag_v3_phase%d_animations.tres" % p
		var lib := load(path) as AnimationLibrary if ResourceLoader.exists(path) else null
		_check(lib != null, "GĐ%d nạp được thư viện v3" % p)
		if lib == null:
			continue
		libs[p] = lib
		_check(lib.get_animation_list().size() == WANT[p], "GĐ%d đủ %d animation (%d)" % [p, WANT[p], lib.get_animation_list().size()])
		_check_tracks(p, lib, layout, textures)
	var bytes := 0
	for t: Texture2D in textures:
		bytes += t.get_image().get_data().size()
	var mb := bytes / 1048576.0
	_check(textures.size() == 27 and mb < MAX_MB, "27 sheet, tổng VRAM %.1f MB (< %.0f)" % [mb, MAX_MB])
	_check_code_names(libs)
	_check_assembly_frame()
	print("RESULT fails=", _fails)
	quit(1 if _fails > 0 else 0)


func _check_tracks(p: int, lib: AnimationLibrary, layout: Dictionary, textures: Dictionary) -> void:
	var bad: Array[String] = []
	for anim_name in lib.get_animation_list():
		var a := lib.get_animation(anim_name)
		var v := {}
		for t: String in TRACKS:
			var i := a.find_track(NodePath("Sprite3D:" + t), Animation.TYPE_VALUE)
			if i < 0 or a.track_get_key_count(i) == 0 or a.track_get_key_time(i, 0) != 0.0:
				bad.append("%s thiếu track %s" % [anim_name, t])
			else:
				v[t] = a.track_get_key_value(i, 0)
		if v.size() != TRACKS.size():
			continue
		var tex := v.texture as Texture2D
		if not tex.resource_path.begins_with(DIR + "spritesheets_v3/") or not ("_phase%d_" % p) in tex.resource_path:
			bad.append("%s dùng sheet lạ %s" % [anim_name, tex.resource_path])
			continue
		textures[tex] = true
		var e: Dictionary = layout.get(tex.resource_path.get_file(), {})
		if e.is_empty() or int(e.src_cell[0]) != CELL[p] or int(e.row) != p - 1:
			bad.append("%s không khớp layout" % anim_name)
			continue
		if tex.get_size() != Vector2(v.hframes * e.cell[0], v.vframes * e.cell[1]):
			bad.append("%s: khung không khớp kích thước ảnh" % anim_name)
		# Đặt đúng offset thì điểm (0, 0) của khung gốc vẫn nằm đúng chỗ cũ, tức là chân không nhảy vị trí.
		var want: Vector2 = FEET_OFFSET[p] + Vector2(e.origin[0] + e.cell[0] / 2.0 - CELL[p] / 2.0, -(e.origin[1] + e.cell[1] / 2.0 - CELL[p] / 2.0))
		if not (v.offset as Vector2).is_equal_approx(want):
			bad.append("%s offset %s, cần %s" % [anim_name, v.offset, want])
	_check(bad.is_empty(), "GĐ%d mọi animation đủ track, đúng sheet, đúng offset %s" % [p, bad.slice(0, 4)])


## Mọi tên animation code boss gọi phải có sẵn ở từng giai đoạn mà chiêu đó được dùng.
func _check_code_names(libs: Dictionary) -> void:
	var uses := {"idle": [1, 2, 3], "walk": [1, 2, 3], "hurt": [1, 2, 3], "enrage": [1, 2, 3], "death": [3]}
	var data := FileAccess.get_file_as_string(DATA)
	var paths := {}
	for m in _regex("(?m)^\\[ext_resource[^\\n]*path=\"([^\"]+)\"[^\\n]* id=\"([^\"]+)\"").search_all(data):
		paths[m.get_string(2)] = m.get_string(1)
	var skills := 0
	for block in data.split("[sub_resource "):
		var used := _regex("(?m)^skill = ExtResource\\(\"([^\"]+)\"\\)").search(block)
		if used == null:
			continue
		var phases := range(_int_of(block, "min_phase", 0) + 1, mini(_int_of(block, "max_phase", 2), 2) + 2)
		var names: Array[String] = []
		var own := _regex("(?m)^anim = \"([a-z_]+)\"").search(block)
		if own:
			names.append(own.get_string(1))
		for scene: String in _ext_paths(paths[used.get_string(1)]):
			for script: String in _ext_paths(scene) if scene.ends_with(".tscn") else []:
				if script.ends_with("_skill.gd"):
					skills += 1
					for m in _regex("_anim\\(&?\"([a-z_]+)\"").search_all(FileAccess.get_file_as_string(script)):
						names.append(m.get_string(1))
		for n in names:
			var l: Array = uses.get_or_add(n, [])
			for p: int in phases:
				if not p in l:
					l.append(p)
	_check(skills == 24, "đọc được 24 chiêu của boss (%d)" % skills)
	for base: String in uses:
		var missing: Array[String] = []
		for p: int in uses[base]:
			for d: String in DIRS:
				if not libs.has(p) or not (libs[p] as AnimationLibrary).has_animation("%s_%s" % [base, d]):
					missing.append("GĐ%d/%s_%s" % [p, base, d])
		_check(missing.is_empty(), "animation '%s' có ở các giai đoạn %s dùng nó %s" % [base, uses[base], missing.slice(0, 3)])


func _int_of(block: String, key: String, default: int) -> int:
	var m := _regex("(?m)^%s = (-?\\d+)" % key).search(block)
	return int(m.get_string(1)) if m else default


func _ext_paths(path: String) -> Array[String]:
	var out: Array[String] = []
	for m in _regex("(?m)^\\[ext_resource[^\\n]*path=\"([^\"]+)\"").search_all(FileAccess.get_file_as_string(path)):
		out.append(m.get_string(1))
	return out


func _regex(pattern: String) -> RegEx:
	return RegEx.create_from_string(pattern)


## Hiệu ứng ghép hình đọc điểm ảnh trực tiếp nên cần một khung màu thật, giống khung đầu của idle GĐ1 gốc.
func _check_assembly_frame() -> void:
	var tex := load(DIR + "spritesheets_v3/wood_stag_v3_assembly_frame.png") as Texture2D \
		if ResourceLoader.exists(DIR + "spritesheets_v3/wood_stag_v3_assembly_frame.png") else null
	_check(tex != null and tex.get_size() == Vector2(384, 384), "có khung ghép hình 384×384")
	if tex == null:
		return
	var src := Image.load_from_file(ProjectSettings.globalize_path(DIR + "spritesheets_v2/wood_stag_v2_phase1_idle.png"))
	var a := src.get_region(Rect2i(0, 0, 384, 384))
	var b := tex.get_image()
	var diff := 0
	for y in range(0, 384, 3):
		for x in range(0, 384, 3):
			var ca := a.get_pixel(x, y)
			if absf(ca.a - b.get_pixel(x, y).a) > 0.01 or (ca.a > 0.5 and not ca.is_equal_approx(b.get_pixel(x, y))):
				diff += 1
	_check(diff == 0, "khung ghép hình giống hệt khung gốc (%d điểm lệch)" % diff)
