extends SceneTree
# Chạy: godot --headless --path . -s res://scripts/tests/forest_gate_check.gd
# Kiểm tra cổng giữa map chính và Rừng Mộc Linh: hai chiều, điểm xuất hiện có thật, không vừa tới đã bị kéo về.
const MAIN := "res://levels/level1/wood.tscn"
const CAVE := "res://levels/level1/ritual_keeper_cave.tscn"
const CAVE_ENTRANCE := "res://scenes/objects/ritual_cave/ritual_cave_entrance.tscn"
## Nhảy đôi cao 7,7 m; mặt đất cao nhất dọc ranh giới là 24,9 m.
const MIN_WALL_TOP := 24.9 + 10.0
var _fails := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, msg: String) -> void:
	if ok:
		print("PASS ", msg)
	else:
		_fails += 1
		print("FAIL ", msg)


## Phần thuộc tính của từng node trong file .tscn, khóa là "cha/tên". Đọc dạng chữ vì script trong scene cần autoload.
func _nodes(path: String) -> Dictionary:
	var out := {}
	var head := RegEx.create_from_string('^\\[node name="([^"]+)"[^\\n]*? parent="([^"]+)"')
	for part in FileAccess.get_file_as_string(path).replace("\r\n", "\n").split("\n[node "):
		var m := head.search("[node " + part)
		if m:
			var parent := m.get_string(2)
			out[m.get_string(1) if parent == "." else parent + "/" + m.get_string(1)] = part.get_slice("\n[", 0)
	return out


func _prop(body: String, key: String) -> String:
	var m := RegEx.create_from_string('(?m)^%s = "?([^"\\n]*)"?$' % key).search(body)
	return m.get_string(1) if m else ""


func _origin(body: String) -> Vector3:
	var t: Variant = str_to_var(_prop(body, "transform"))
	return (t as Transform3D).origin if t is Transform3D else Vector3.INF


func _gates_to(nodes: Dictionary, scene: String) -> Array:
	return nodes.keys().filter(func(n: String) -> bool: return _prop(nodes[n], "target_scene_path") == scene)


func _run() -> void:
	var main := _nodes(MAIN)
	var forest := _nodes(MocLinhRegion.SCENE)
	for pair: Array in [["map chính", main, MocLinhRegion.SCENE, forest, 13], ["rừng", forest, MAIN, main, 10]]:
		var here: Dictionary = pair[1]
		var there: Dictionary = pair[3]
		var gates := _gates_to(here, pair[2])
		_check(gates.size() == 1, "%s có đúng một cổng sang bên kia (%d)" % [pair[0], gates.size()])
		if gates.is_empty():
			continue
		var spawn := "SpawnPoints/" + _prop(here[gates[0]], "target_spawn_id")
		_check(there.has(spawn) and there.has(spawn + "/WalkTarget"), "%s: điểm đến %s có ở scene kia" % [pair[0], spawn])
		var gate := _origin(here[gates[0]])
		for n: String in here:
			if n.begins_with("SpawnPoints/") and n.count("/") == 1:
				# Hộp cổng 9 × 2 m (x, z): cách mép hộp ít nhất 2 m.
				var d := (_origin(here[n]) - gate).abs()
				_check(d.x > 4.5 + 2.0 or d.z > 1.0 + 2.0, "%s: %s không nằm sát cổng" % [pair[0], n])
		var walls := here.keys().filter(func(n: String) -> bool: return n.begins_with("ForestBoundary/"))
		_check(walls.size() >= int(pair[4]), "%s có đủ tường ranh giới (%d đoạn)" % [pair[0], walls.size()])
		_check(there.has(spawn + "/WalkTarget/Step2"), "%s: đường đi xuyên dải cây ở phía kia có nhiều chặng (luôn đi hết)" % pair[0])
	_check(_prop(forest.get("WoodGate/Transition", ""), "enter_flag") == "moc.forest_fence.gate_open", "quay về thì cổng rào mở, không kẹt sau rào")
	_check(forest.has("SpawnPoints/Default"), "rừng có điểm xuất hiện mặc định")
	# Cờ lưu của vật nhặt / vùng khám phá tính từ đường dẫn node: đổi tên node gốc là save cũ mất dấu.
	var root_name := RegEx.create_from_string('(?m)^\\[node name="([^"]+)" type="Node3D"(?![^\\n]*parent=)')
	_check(root_name.search(FileAccess.get_file_as_string(MocLinhRegion.SCENE)).get_string(1) == "Stage", "node gốc của rừng tên Stage như map chính")
	var size := RegEx.create_from_string('id="BoxShape3D_boundary_1"\\]\\nsize = (Vector3\\([^)]*\\))')
	for path: String in [MAIN, MocLinhRegion.SCENE]:
		var m := size.search(FileAccess.get_file_as_string(path).replace("\r\n", "\n"))
		var body: String = _nodes(path).get("ForestBoundary/Wall1", "")
		var top := _origin(body).y + (str_to_var(m.get_string(1)) as Vector3).y * 0.5 if m and body != "" else 0.0
		_check(top >= MIN_WALL_TOP, "%s: đỉnh tường %.1f m" % [path.get_file(), top])
	var exits := _gates_to(_nodes(CAVE), MocLinhRegion.SCENE)
	_check(exits.size() == 1, "cửa hang dẫn ra rừng")
	_check(_nodes(CAVE_ENTRANCE).has("SpawnPoints/FromRitualCave") and forest.has("MQ_MOC_06A/RitualCaveEntrance"),
		"rừng có chỗ đứng trước cửa hang")
	print("RESULT fails=", _fails)
	quit(1 if _fails > 0 else 0)
