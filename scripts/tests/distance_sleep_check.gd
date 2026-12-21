extends SceneTree
# Chạy: godot --headless --path . -s res://scripts/tests/distance_sleep_check.gd
# Kiểm tra quy tắc ngủ / thức theo khoảng cách và cách DistanceSleep áp dụng cho cả nhóm.
var _fails := 0


## Nhân vật giả: chỉ có ba hàm mà DistanceSleep gọi.
class Dummy extends Node3D:
	var asleep := false
	var allowed := true
	func can_sleep() -> bool: return allowed
	func is_asleep() -> bool: return asleep
	func set_asleep(on: bool) -> void: asleep = on


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, msg: String) -> void:
	if ok:
		print("PASS ", msg)
	else:
		_fails += 1
		print("FAIL ", msg)


func _dummy(pos: Vector3, allowed := true) -> Dummy:
	var d := Dummy.new()
	d.allowed = allowed
	d.add_to_group(DistanceSleep.GROUP)
	root.add_child(d)
	d.global_position = pos
	return d


func _run() -> void:
	_check(DistanceSleep.next_state(false, 56.0, true), "xa thì ngủ")
	_check(not DistanceSleep.next_state(false, 50.0, true), "đang thức, trong khoảng đệm: vẫn thức")
	_check(DistanceSleep.next_state(true, 50.0, true), "đang ngủ, trong khoảng đệm: vẫn ngủ")
	_check(not DistanceSleep.next_state(true, 47.0, true), "lại gần thì thức")
	_check(not DistanceSleep.next_state(true, 200.0, false), "không được phép ngủ thì phải thức")

	var near := _dummy(Vector3(10, 0, 0))
	var far := _dummy(Vector3(0, 0, 80))
	var above := _dummy(Vector3(10, 70, 0))
	var busy := _dummy(Vector3(0, 0, 80), false)
	DistanceSleep.update_group(self, Vector3.ZERO, false)
	_check(not near.asleep and far.asleep and not busy.asleep, "chỉ nhân vật ở xa và đang rảnh ngủ")
	_check(not above.asleep, "khoảng cách tính trên mặt phẳng ngang (người chơi đứng trên núi)")
	DistanceSleep.update_group(self, Vector3(0, 0, 60), false)
	_check(near.asleep and not far.asleep, "người chơi đi sang chỗ khác thì đổi lượt")
	DistanceSleep.update_group(self, Vector3.ZERO, true)
	_check(not near.asleep and not far.asleep, "đang cutscene: mọi nhân vật thức")
	print("RESULT fails=", _fails)
	quit(1 if _fails > 0 else 0)
