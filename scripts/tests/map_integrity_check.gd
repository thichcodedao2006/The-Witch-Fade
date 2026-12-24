extends SceneTree
# Chạy: godot --headless --path . -s res://scripts/tests/map_integrity_check.gd
# Hai map Mộc Quốc và Rừng Mộc Linh không bị mất phần nào sau khi gộp nhánh: tài nguyên, đường dẫn node, quái, cảnh mở cổng.
const MAIN := "res://levels/level1/wood.tscn"
const FOREST := "res://levels/level1/moc_linh_forest.tscn"
var _fails := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, msg: String) -> void:
	if ok:
		print("PASS ", msg)
	else:
		_fails += 1
		print("FAIL ", msg)


func _all(pattern: String, text: String) -> Array:
	return RegEx.create_from_string(pattern).search_all(text).map(func(m: RegExMatch) -> String: return m.get_string(1))


## Tài nguyên được dùng mà không khai báo: Godot bỏ cả scene, map không nạp được.
func _missing_resources(text: String) -> Array:
	var out := []
	for kind: String in ["ext", "sub"]:
		var known := {}
		for id: String in _all('(?m)^\\[%s_resource [^\\n]*? ?id="([^"]+)"\\]' % kind, text):
			known[id] = true
		for id: String in _all('%sResource\\("([^"]+)"\\)' % kind.capitalize(), text):
			if not known.has(id) and not out.has(id):
				out.append(id)
	return out


## Đường dẫn node → phần chữ của node đó.
func _nodes(text: String) -> Dictionary:
	var out := {}
	var head := RegEx.create_from_string('^\\[node name="([^"]+)"[^\\n]*? parent="([^"]+)"')
	for part in text.split("\n[node "):
		var m := head.search("[node " + part)
		if m:
			var parent := m.get_string(2)
			out[m.get_string(1) if parent == "." else parent + "/" + m.get_string(1)] = part.get_slice("\n[", 0)
	return out


## NodePath trỏ tới node đặt ngay trong scene này (bỏ qua node nằm trong scene con và đường dẫn có thuộc tính).
func _broken_paths(nodes: Dictionary, roots: Array) -> Array:
	var out := []
	for path: String in nodes:
		for target: String in _all('NodePath\\("([^":]+)"\\)', nodes[path]):
			var full := ("/r/" + path).path_join(target).simplify_path().trim_prefix("/r/")
			if roots.has(full.get_slice("/", 0)) and not nodes.has(full):
				out.append("%s → %s" % [path, target])
	return out


func _run() -> void:
	var texts := {}
	var all_nodes := {}
	for path: String in [MAIN, FOREST]:
		texts[path] = FileAccess.get_file_as_string(path).replace("\r\n", "\n")
		all_nodes[path] = _nodes(texts[path])
		var missing := _missing_resources(texts[path])
		_check(missing.is_empty(), "%s: mọi tài nguyên đều được khai báo %s" % [path.get_file(), missing])
	var main: Dictionary = all_nodes[MAIN]
	var forest: Dictionary = all_nodes[FOREST]
	var knights := ["ForestGateKnights", "NPCs"]
	_check(main.has("ForestGateKnights/OpenGateCutScene/KnightOpenGate"), "map chính có cảnh kị sĩ mở cổng rào")
	var broken := _broken_paths(main, knights).filter(func(s: String) -> bool: return s.contains("Knight"))
	_check(broken.is_empty(), "điểm tuần và cảnh mở cổng trỏ đúng node %s" % [broken])
	for group: Array in [["WolfGroup", 4], ["WolfGroup2", 2], ["WolfGroup3", 4], ["VineGroup", 6]]:
		var members := forest.keys().filter(func(n: String) -> bool: return n.begins_with(group[0] + "/"))
		_check(forest.has(group[0]) and members.size() == group[1], "rừng: %s đủ %d con (%d)" % [group[0], group[1], members.size()])
	for path: String in [MAIN, FOREST]:
		var sun: String = all_nodes[path]["Sun"]
		var opacity := _all("(?m)^shadow_opacity = ([0-9.]+)$", sun)
		_check(sun.contains("shadow_enabled = true") and opacity == ["0.5"], "%s: có bóng nắng, độ đậm %s" % [path.get_file(), opacity])
	print("RESULT fails=", _fails)
	quit(1 if _fails > 0 else 0)
