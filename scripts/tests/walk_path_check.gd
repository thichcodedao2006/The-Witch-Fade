extends SceneTree
# Chạy: godot --headless --path . -s res://scripts/tests/walk_path_check.gd
# Đường đi tự động trong cutscene qua cổng: các điểm nối tiếp nhau, dừng đúng lúc, không đứng khựng giữa đường.
var _fails := 0


## Người đi giả: ghi lại các lần được yêu cầu đi, mỗi lần tốn một khoảng khung hình cố định.
class Walker extends Node3D:
	var calls: Array[Dictionary] = []
	var frames_per_leg := 6

	func walk_to_point(target: Vector3, speed: float, max_duration: float, stop_dist := 0.35, stop_at_end := true) -> void:
		calls.append({"to": target, "speed": speed, "time": max_duration, "stop": stop_at_end, "dist": stop_dist})
		for i in frames_per_leg:
			await get_tree().physics_frame
		global_position = target


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, msg: String) -> void:
	if ok:
		print("PASS ", msg)
	else:
		_fails += 1
		print("FAIL ", msg)


func _marker(parent: Node, pos: Vector3) -> Marker3D:
	var m := Marker3D.new()
	parent.add_child(m)
	m.position = pos
	return m


func _run() -> void:
	var base := Node3D.new()
	root.add_child(base)
	base.position = Vector3(100, 0, 0)
	var first := _marker(base, Vector3(1, 0, 0))
	_check(WalkPath.points(null).is_empty(), "không có điểm đích thì không đi")
	_check(WalkPath.points(first) == PackedVector3Array([Vector3(101, 0, 0)]), "một điểm: giống cách đi cũ")
	_marker(first, Vector3(0, 0, 5))
	first.add_child(Node3D.new())
	_marker(first, Vector3(2, 0, 9))
	_check(WalkPath.points(first) == PackedVector3Array([Vector3(101, 0, 0), Vector3(101, 0, 5), Vector3(103, 0, 9)]),
		"điểm con là các chặng sau, theo thứ tự, bỏ qua node không phải Marker3D")
	var walker := Walker.new()
	root.add_child(walker)
	walker.global_position = Vector3(101, 0, 0)
	await WalkPath.walk(walker, first, 0.7, 10.0)
	_check(walker.calls.size() == 3 and walker.calls.map(func(c: Dictionary) -> bool: return c.stop) == [false, false, true],
		"chỉ dừng ở điểm cuối, qua các điểm giữa thì đi tiếp")
	_check(walker.calls[2].time < walker.calls[0].time and is_equal_approx(walker.calls[0].time, 10.0), "thời gian tối đa tính cho cả đường")
	walker.calls.clear()
	walker.global_position = Vector3(101, 0, 0)
	await WalkPath.walk(walker, first, 0.7, 0.05)
	_check(walker.calls.size() == 3, "đường nhiều chặng luôn đủ giờ đi hết, không dừng giữa dải cây (%d chặng)" % walker.calls.size())
	walker.calls.clear()
	walker.frames_per_leg = 400
	await WalkPath.walk(walker, first, 0.7, 0.05)
	_check(walker.calls.size() < 3, "bị kẹt thì vẫn hết giờ và trả điều khiển (%d chặng)" % walker.calls.size())
	var lone := _marker(base, Vector3(50, 0, 0))
	walker.calls.clear()
	walker.frames_per_leg = 1
	await WalkPath.walk(walker, lone, 0.7, 1.25)
	_check(is_equal_approx(walker.calls[0].time, 1.25), "một điểm: giữ đúng thời gian đã đặt như cũ")
	print("RESULT fails=", _fails)
	quit(1 if _fails > 0 else 0)
