extends SceneTree
# Chạy: godot --headless --path . -s res://scripts/tests/horse_ride_check.gd
# Cưỡi ngựa sang làng kia: chỉ mở khi MỌI cây chắn cầu đã bị phá; lựa chọn trong thoại bật đúng cờ của cảnh trong map.
const MAP := "res://levels/level1/wood.tscn"
const KEEPERS := {"novice_horse_keeper": "moc.horse_ride.to_trade", "trade_horse_keeper": "moc.horse_ride.to_origin"}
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
	var world := root.get_node("WorldState")
	var logs := []
	for i in 2:
		var tree: Node = load("res://scenes/objects/fallen_tree/fallen_dead_tree.tscn").instantiate()
		tree.state_flag = "test.bridge_log"      # hai cây chung một cờ, giống trong map
		root.add_child(tree)
		logs.append(tree)
	var ride: Node = load("res://scripts/cutscene/horse_ride.gd").new()
	ride.trigger_flag = "test.ride"
	ride.road_flag = "test.bridge_open"
	ride.blockers.assign(logs)
	root.add_child(ride)
	await process_frame
	_check(not world.is_set("test.bridge_open"), "còn cây chắn cầu: chưa mở")
	logs[0].destroyed.emit(logs[0])
	_check(not world.is_set("test.bridge_open"), "phá một cây: vẫn chưa mở")
	logs[1].destroyed.emit(logs[1])
	_check(world.is_set("test.bridge_open"), "phá hết cây: đường mở")

	var map := FileAccess.get_file_as_string(MAP)
	for id: String in KEEPERS:
		var timeline := FileAccess.get_file_as_string("res://dialog/timelines/%s_ride.dtl" % id)
		_check(timeline.contains('[signal arg="flag:%s"]' % KEEPERS[id]) and map.contains('trigger_flag = "%s"' % KEEPERS[id]),
			"%s: đồng ý thì bật đúng cảnh cưỡi ngựa" % id)
	for id: String in KEEPERS:
		var flags := {"moc.bridge.open": false, "moc.gate.cleared": false, "moc.village.cleared": false}
		var picks := []
		var npc: Node = load("res://scenes/npc/npc.gd").new()
		npc.data = load("res://resources/npc/moc/%s.tres" % id)
		for f: String in flags:
			world.set_flag(f, false)
		picks.append(npc.pick_dialog().timeline)
		for f: String in flags:
			world.set_flag(f, true)
			picks.append(npc.pick_dialog().timeline)
		npc.free()
		_check(picks == [id + "_blocked", id + "_bees", id + "_bees", id + "_ride"], "%s: chỉ mời khi cầu thông và hết ong %s" % [id, picks])
	print("RESULT fails=", _fails)
	quit(1 if _fails > 0 else 0)
