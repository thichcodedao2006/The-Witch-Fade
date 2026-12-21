extends SceneTree
# Chạy: godot --headless --path . -s res://scripts/tests/web_model_deps_check.gd
# Mọi thứ Godot cần để dựng mô hình 3D (.glb/.gltf) của bản web phải nằm trong danh sách xuất của preset "Web".
# Thiếu ảnh thì mô hình hiện trắng trên web (tường lâu đài, hoa, nấm từng bị vậy) mà bản PC vẫn bình thường.
# Ngoại lệ duy nhất là LEFT_OUT trong tools/web_export/sync_web_preset.py (ảnh chi tiết nhà làng, cố ý bỏ).
const PRESET := "res://export_presets.cfg"
const SYNC := "res://tools/web_export/sync_web_preset.py"
var _fails := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, msg: String) -> void:
	if ok:
		print("PASS ", msg)
	else:
		_fails += 1
		print("FAIL ", msg)


func _web_preset(key: String, default: Variant) -> Variant:
	var cfg := ConfigFile.new()
	cfg.load(PRESET)
	for section in cfg.get_sections():
		if section.begins_with("preset.") and section.count(".") == 1 and cfg.get_value(section, "name", "") == "Web":
			return cfg.get_value(section, key, default)
	return default


func _web_files() -> PackedStringArray:
	return _web_preset("export_files", PackedStringArray())


func _left_out() -> Dictionary:
	var src := FileAccess.get_file_as_string(SYNC)
	var kit := RegEx.create_from_string('VILLAGE_KIT = "([^"]+)"').search(src).get_string(1)
	var block := src.get_slice("LEFT_OUT = tuple(", 1).get_slice("))", 0)
	var out := {}
	for m in RegEx.create_from_string('"(T_\\w+)"').search_all(block):
		out[kit + m.get_string(1) + ".png"] = true
	return out


func _run() -> void:
	var files := _web_files()
	var have := {}
	for f in files:
		have[f] = true
	var left_out := _left_out()
	_check(files.size() > 1000, "đọc được danh sách xuất của preset Web (%d file)" % files.size())
	_check(left_out.size() == 5, "đọc được 5 ảnh cố ý bỏ ngoài (%d)" % left_out.size())
	# Godot tự xuất kèm ảnh mà vật liệu trong scene thường cần (vd. lâu đài gộp): phải chặn bằng exclude_filter.
	var exclude := (_web_preset("exclude_filter", "") as String).split(", ")
	var not_excluded := left_out.keys().filter(func(p: String) -> bool: return p.trim_prefix("res://") not in exclude)
	_check(not_excluded.is_empty(), "ảnh cố ý bỏ ngoài nằm trong exclude_filter của preset Web%s" % ("" if not_excluded.is_empty() else ", thiếu " + ", ".join(not_excluded)))
	var models := 0
	for f in files:
		if not (f.ends_with(".glb") or f.ends_with(".gltf")):
			continue
		models += 1
		var missing: Array[String] = []
		for d in ResourceLoader.get_dependencies(f):
			var p: String = d.get_slice("::", 2) if d.contains("::") else d
			if p.begins_with("uid://"):
				p = ResourceUID.get_id_path(ResourceUID.text_to_id(p))
			if not have.has(p) and not left_out.has(p):
				missing.append(p)
		_check(missing.is_empty(), "%s đủ phụ thuộc trên web%s" % [f.get_file(), "" if missing.is_empty() else ", thiếu " + ", ".join(missing)])
	_check(models > 0, "có kiểm mô hình 3D (%d), không phải chạy rỗng" % models)
	print("RESULT fails=%d" % _fails)
	quit(1 if _fails else 0)
