extends SceneTree
# Chạy: godot --headless --path . -s res://scripts/tests/water_trough_check.gd
# Máng nước: uống thì cạn, cạn thì báo cần nước, chỉ hết báo khi đã đổ đầy; việc của ngựa và người nuôi không chồng nhau.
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
	var trough: Node3D = load("res://scenes/village/water_trough.tscn").instantiate()
	root.add_child(trough)
	var step_script: GDScript = load("res://scripts/npc/routine/steps/trough_step.gd")
	var steps := []
	for job in 3:
		var s: Node = step_script.new()
		s.trough = trough
		s.job = job
		steps.append(s)
	var full_y: float = trough.water.position.y
	_check(not trough.needs_water and trough.water.visible, "vào map: máng đầy")
	_check(steps[0].has_work() and not steps[1].has_work() and not steps[2].has_work(), "còn nước: chỉ ngựa có việc")
	trough.drink(5.0)
	_check(trough.water.position.y < full_y and not trough.needs_water, "uống thì mặt nước thấp xuống")
	trough.drink(1000.0)
	_check(trough.needs_water and not trough.water.visible, "uống cạn: cần nước, không còn mặt nước")
	_check(not steps[0].has_work() and steps[1].has_work() and steps[2].has_work(), "máng cạn: chỉ người nuôi có việc")
	trough.refill(1.0)
	_check(trough.needs_water and trough.water.visible, "đổ dở: vẫn cần đổ tiếp")
	trough.refill(1000.0)
	_check(not trough.needs_water and is_equal_approx(trough.water.position.y, full_y), "đổ đầy: mặt nước về chỗ cũ")
	for s in steps:
		s.free()
	print("RESULT fails=", _fails)
	quit(1 if _fails > 0 else 0)
