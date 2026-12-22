extends SceneTree
# Chạy: godot --headless --path . -s res://scripts/tests/web_shader_wait_check.gd
# Bản web: lần đầu vào game, màn hình nạp chờ trình duyệt dịch xong gói shader (tools/web_export/shader_warm.js)
# rồi mới cho chơi, để cutscene và khu vực đầu game không khựng vì phải dừng dịch shader.
# Không được kẹt mãi: có giới hạn thời gian. Chờ lúc map mới đã nạp nhưng chưa vào cây, để Godot không xin shader chen ngang.
const WAIT := "res://scripts/utils/web_shader_wait.gd"
const GM := "res://scripts/auto_load/managers/game_manager.gd"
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
	_check(ResourceLoader.exists(WAIT), "có %s" % WAIT)
	if ResourceLoader.exists(WAIT):
		var w: GDScript = load(WAIT)
		var seq := [0.0, 0.5, 1.0]
		var seen := []
		var got: float = await w.call("wait", self, func() -> float: return seq.pop_front() if seq.size() > 1 else seq[0],
			func(p: float) -> void: seen.append(p), 5000)
		_check(is_equal_approx(got, 1.0) and seen == [0.0, 0.5], "chờ tới khi báo 1, màn hình nạp nhận 0 và 0,5 (nhận %s, trả %s)" % [seen, got])

		var t0 := Time.get_ticks_msec()
		got = await w.call("wait", self, func() -> float: return 0.2, Callable(), 50)
		var took := Time.get_ticks_msec() - t0
		_check(is_equal_approx(got, 0.2) and took < 1000, "trình duyệt không bao giờ báo xong: hết giờ thì thôi chờ (%d ms)" % took)

		var frames := [0]
		var count := func() -> void: frames[0] += 1
		process_frame.connect(count)
		got = await w.call("wait", self, func() -> float: return 1.0, Callable(), 5000)
		process_frame.disconnect(count)
		_check(is_equal_approx(got, 1.0) and frames[0] == 0, "đã dịch xong từ trước: không chờ khung nào (%d khung)" % frames[0])

		_check(is_equal_approx(float(w.call("js_progress")), 1.0), "không chạy trên web (không có ShaderWarm): tiến độ 1, không bắt chờ")

		# Đã hết giờ một lần (trình duyệt kẹt, không bao giờ báo xong): các lần chuyển khu sau không chờ lại 120 giây nữa.
		w.set("gave_up", false)
		await w.call("wait", self, func() -> float: return 0.2, Callable(), 30)
		frames[0] = 0
		process_frame.connect(count)
		got = await w.call("wait", self, func() -> float: return 0.2, Callable(), 5000)
		process_frame.disconnect(count)
		_check(is_equal_approx(got, 0.2) and frames[0] == 0, "đã hết giờ một lần: lần sau không chờ nữa (%d khung)" % frames[0])
		w.set("gave_up", false)

	# Cả lúc bắt đầu chơi lẫn lúc chuyển khu đều chờ, sau khi nạp xong map và trước khi đưa map vào cây.
	var src := FileAccess.get_file_as_string(GM)
	for f in ["start_game", "change_area"]:
		var body := _func_body(src, f)
		var load_at := body.find("_load_area(")
		var wait_at := body.find("_wait_web_shaders(", load_at)
		var enter_at := body.find("_enter_scene(", load_at)
		var inst_at := body.find(".instantiate()", load_at)
		var after := wait_at > load_at and load_at >= 0
		var before := (enter_at < 0 or wait_at < enter_at) and (inst_at < 0 or wait_at < inst_at)
		_check(after and before and body.count("_wait_web_shaders(") == body.count("_load_area("),
			"%s: chờ dịch shader sau mỗi lần nạp map, trước khi đưa map vào cây" % f)
	_check(src.contains("func _wait_web_shaders("), "GameManager có _wait_web_shaders")
	print("RESULT fails=%d" % _fails)
	quit(1 if _fails else 0)


static func _func_body(src: String, name: String) -> String:
	var at := src.find("\nfunc %s(" % name)
	if at < 0:
		return ""
	var end := src.find("\nfunc ", at + 1)
	return src.substr(at, (end if end > 0 else src.length()) - at)
