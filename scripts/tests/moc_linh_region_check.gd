extends SceneTree
# Chạy: godot --headless --path . -s res://scripts/tests/moc_linh_region_check.gd
# Kiểm tra ranh giới Rừng Mộc Linh với các mốc đã biết của map.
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
	for p: Vector3 in [Vector3(139.2, 19, 30.2), Vector3(284, 1, 52), Vector3(54, 33, 66), Vector3(60, 1, 125)]:
		_check(MocLinhRegion.contains(p), "%s thuộc rừng" % p)
	for p: Vector3 in [Vector3(158, 1, 104), Vector3(359, 1, 110), Vector3(102, 7, 184), Vector3(314, 1, 40), Vector3(93, 7, 162)]:
		_check(not MocLinhRegion.contains(p), "%s thuộc map chính" % p)
	const WOOD := "res://levels/level1/wood.tscn"
	_check(MocLinhRegion.resolve_area(WOOD, Vector3(139.2, 19, 30.2)) == MocLinhRegion.SCENE, "checkpoint miếu trong save cũ")
	_check(MocLinhRegion.resolve_area(WOOD, Vector3(359, 1, 110)) == WOOD, "checkpoint map chính giữ nguyên")
	_check(MocLinhRegion.resolve_area(WOOD, null) == WOOD, "save không có vị trí")
	_check(MocLinhRegion.resolve_area(MocLinhRegion.SCENE, Vector3(200, 1, 120)) == MocLinhRegion.SCENE, "vùng mở rộng phía nam")
	print("RESULT fails=", _fails)
	quit(1 if _fails > 0 else 0)
