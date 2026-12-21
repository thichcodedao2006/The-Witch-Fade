extends SceneTree
# Chạy: godot --headless --path . -s res://scripts/tests/web_loading_screen_check.gd
# Bản web nạp khu chậm hơn PC nhiều: mọi lần chuyển khu đều hiện màn loading có thanh tiến độ,
# thay vì để màn mờ (đen, hay trắng như cửa hang ong) đứng yên mà người chơi tưởng máy bị treo.
# Bản PC giữ như cũ: chỉ hiện khi được yêu cầu (Chơi tiếp từ menu).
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
	var gm := root.get_node("GameManager")
	var was_web: bool = gm._web
	gm._web = false
	_check(not gm.wants_loading_screen({}), "PC: chuyển khu thường không hiện màn loading")
	_check(gm.wants_loading_screen({"loading_screen": true}), "PC: Chơi tiếp từ menu vẫn hiện màn loading")
	gm._web = true
	_check(gm.wants_loading_screen({}), "web: chuyển khu thường hiện màn loading")
	_check(gm.wants_loading_screen({"fade_color": Color.WHITE, "skip_fade_out": true}), "web: cửa hang ong (mờ trắng) hiện màn loading")
	_check(not gm.wants_loading_screen({"loading_screen": false}), "web: chỗ nào cố ý tắt thì vẫn tắt được")
	gm._web = was_web
	print("RESULT fails=%d" % _fails)
	quit(1 if _fails else 0)
