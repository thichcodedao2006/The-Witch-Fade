extends SceneTree
# Chạy: godot --path . --script res://scripts/tests/loading_screen_test.gd  (cần cửa sổ/GPU; headless cũng chạy được)
# Kiểm tra màn hình Loading: tham chiếu export, mây chuyển động, thanh tiến độ, nạp scene nền, chụp ảnh.
var fails := 0
func check(c: bool, msg: String) -> void:
	if c: print("PASS ", msg)
	else:
		fails += 1; print("FAIL ", msg)

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var ls: TWFLoadingScreen = load("res://ui/scenes/loading/loading_screen.tscn").instantiate()
	root.add_child(ls)
	await process_frame
	var world: TWFLoadingWorld = ls.get_node("Screen/Background/World")
	check(world.drift_clouds.size() == 4 and world.drift_clouds.all(func(c): return c != null), "drift_clouds gán đủ 4")
	check(world.sway_clouds.size() == 8 and world.sway_clouds.all(func(c): return c != null), "sway_clouds gán đủ 8")
	check(world.windmill != null and world.flame != null and world.flame_glow != null, "windmill/flame/glow gán")
	check(world.birds.size() == 2 and world.birds[0] != null, "birds gán")
	check(ls.progress_bar != null, "ProgressBar instance có mặt")
	var c0: Vector2 = world.sway_clouds[1].position
	var f0: float = world.drift_clouds[0].position.x
	var r0: float = world.windmill.rotation
	ls.set_info("CHƯƠNG II", "Đầm Lầy")
	ls.set_progress(0.5)
	for i in 120: await process_frame
	check(world.sway_clouds[1].position != c0, "mây trong tranh đung đưa")
	check(world.drift_clouds[0].position.x != f0, "mây xa trôi")
	check(world.windmill.rotation != r0, "cối xay quay")
	var shown: float = ls.progress_bar.get_shown()
	check(shown > 0.3 and shown <= 0.5, "thanh tiến độ chạy mượt tới 0.5 (%.3f)" % shown)
	check(ls.progress_bar.percent_label.text.ends_with("%"), "chữ phần trăm: " + ls.progress_bar.percent_label.text)
	check(ls.title_label.text == "Đầm Lầy", "set_info đổi tên vùng")
	var packed := await ls.load_scene_threaded("res://ui/scenes/loading/loading_progress_bar.tscn")
	check(packed != null, "load_scene_threaded trả về PackedScene")
	check(ls.progress_bar.get_shown() >= 0.995, "thanh đầy 100% khi nạp xong")
	await ls.close()
	await process_frame
	check(not is_instance_valid(ls), "close() giải phóng màn hình")
	# close() giữa lúc đang nạp: load_scene_threaded trả null, không lỗi get_tree() null.
	var ls2: TWFLoadingScreen = load("res://ui/scenes/loading/loading_screen.tscn").instantiate()
	root.add_child(ls2)
	ls2.close.call_deferred()
	var aborted := await ls2.load_scene_threaded("res://ui/scenes/loading/loading_progress_bar.tscn")
	check(aborted == null, "close() giữa chừng: load_scene_threaded trả null")
	for i in 60: await process_frame
	check(not is_instance_valid(ls2), "close() giữa chừng vẫn giải phóng màn hình")
	print("RESULT fails=", fails)
	quit(fails)
