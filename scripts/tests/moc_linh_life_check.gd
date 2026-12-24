extends SceneTree
# Chạy: godot --headless --path . -s res://scripts/tests/moc_linh_life_check.gd
# Hệ sinh thái rừng Mộc Linh: mỗi bầy sói / heo có ổ ở gần, đuổi theo bầy, hồi khi người chơi đi xa,
# và không dính tới bầy heo của nhiệm vụ Người giữ lễ (MQ_MOC_06A).
const FOREST := "res://levels/level1/moc_linh_forest.tscn"
const PACKS := {
	"WolfGroup": "wolf", "WolfGroup2": "wolf", "WolfGroup3": "wolf", "WolfPack_GoDa": "wolf", "WolfPack_RungThua": "wolf",
	"BoarPack_BaiBun": "boar", "BoarPack_BuiRam": "boar",
}
const QUEST_BOARS := "MQ_MOC_06A/StreamBoarTrial"
var _fails := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, msg: String) -> void:
	if ok:
		print("PASS ", msg)
	else:
		_fails += 1
		print("FAIL ", msg)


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


func _pos(node: String) -> Vector3:
	var m := RegEx.create_from_string("(?m)^transform = Transform3D\\((.*)\\)$").search(node)
	if m == null:
		return Vector3.ZERO
	var v := m.get_string(1).split_floats(",")
	return Vector3(v[9], v[10], v[11])


func _num(node: String, key: String) -> float:
	var m := RegEx.create_from_string("(?m)^%s = ([0-9.-]+)$" % key).search(node)
	return m.get_string(1).to_float() if m else 0.0


func _flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


func _run() -> void:
	var text := FileAccess.get_file_as_string(FOREST).replace("\r\n", "\n")
	var nodes := _nodes(text)
	var dens := {"wolf": [], "boar": []}
	for path: String in nodes:
		if path.begins_with("Dens/"):
			dens["wolf" if path.contains("Wolf") else "boar"].append(_pos(nodes[path]))
	_check(dens.wolf.size() == 5 and dens.boar.size() == 2, "có 5 hang sói, 2 ổ heo (%d, %d)" % [dens.wolf.size(), dens.boar.size()])
	var quest_home := _pos(nodes[QUEST_BOARS + "/Boar1"])
	for pack: String in PACKS:
		var node: String = nodes.get(pack, "")
		_check(node != "", "có bầy %s" % pack)
		var home := _pos(node)
		var near: Array = dens[PACKS[pack]].filter(func(d: Vector3) -> bool: return _flat(d, home) < 9.0 and absf(d.y - home.y) < 1.5)
		_check(near.size() == 1, "%s: có ổ ngay cạnh" % pack)
		_check(node.contains("shared_aggro = true") and node.contains("shared_home = true"), "%s: đuổi theo bầy, quanh quẩn gần ổ" % pack)
		_check(node.contains("respawn_mode = 2") and _num(node, "min_player_distance") >= 35.0 and _num(node, "respawn_interval") >= 60.0,
			"%s: chỉ hồi khi người chơi đã đi xa" % pack)
		_check(not node.contains("progress_counter") and not node.contains("cleared_flag"), "%s: không cộng vào tiến độ nhiệm vụ" % pack)
		var members := nodes.keys().filter(func(n: String) -> bool: return n.begins_with(pack + "/"))
		_check(members.size() >= 2, "%s: %d con" % [pack, members.size()])
		for m: String in members:
			var at := home + _pos(nodes[m])
			if near.size() == 1 and _flat(at, near[0]) < 4.6:
				_check(false, "%s đứng trong ổ, sẽ bị kẹt" % m)
		if PACKS[pack] == "boar":
			_check(_flat(home, quest_home) > 80.0, "%s: cách xa bầy heo nhiệm vụ" % pack)
	_check(nodes.keys().filter(func(n: String) -> bool: return n.begins_with(QUEST_BOARS + "/")).size() == 5, "bầy heo nhiệm vụ vẫn 5 con")
	print("RESULT fails=", _fails)
	quit(1 if _fails > 0 else 0)
