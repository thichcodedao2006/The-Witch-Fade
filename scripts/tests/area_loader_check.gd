extends SceneTree
# Chạy: godot --headless --path . -s res://scripts/tests/area_loader_check.gd
# Kiểm tra AreaLoader: nạp tuần tự (web) và nạp bằng luồng nền (PC) đều trả scene, báo tiến độ tới 1.0.
const SCENE := "res://scenes/village/wooden_fence.tscn"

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
	var got: Array[float] = []
	for seq: bool in [true, false]:
		got.clear()
		var ps: PackedScene = await AreaLoader.load_scene(self, SCENE, seq,
			func(p: float) -> void: got.append(p))
		_check(ps != null, "nạp được, sequential=%s" % seq)
		_check(got.size() > 0 and is_equal_approx(got[-1], 1.0), "báo tiến độ tới 1.0, sequential=%s" % seq)
		var bad: PackedScene = await AreaLoader.load_scene(self, "res://khong_co.tscn", seq, Callable())
		_check(bad == null, "sai đường dẫn trả null, sequential=%s" % seq)
	# Người gọi đã xin nạp trước (preload_area ở menu) thì vẫn lấy được kết quả.
	ResourceLoader.load_threaded_request(SCENE)
	_check(await AreaLoader.load_scene(self, SCENE, false, Callable()) != null, "nạp trước rồi vẫn lấy được")
	print("RESULT fails=", _fails)
	quit(1 if _fails > 0 else 0)
