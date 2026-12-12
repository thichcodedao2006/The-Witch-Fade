## Self-check menu Cài đặt: godot --path . -s res://scripts/tests/game_settings_check.gd [-- <ảnh.png>]
## Lưu ý: đóng menu = TWFSettings.save_settings() (ghi lại user://settings.cfg với giá trị đang có, phím về mặc định).
## Có tham số ảnh: chụp 2 tab ra <ảnh>_audio.png / _ctrl.png (cần chạy có cửa sổ, không --headless).
extends SceneTree

func _init() -> void:
	_run.call_deferred()

func _run() -> void:
	var ui: Control = (load("res://ui/scenes/settings/game_settings.tscn") as PackedScene).instantiate()
	root.add_child(ui)
	await process_frame
	assert(not ui.visible, "menu phải ẩn lúc đầu")
	assert(ui._can_open(), "PLAYING + không UI khác: phải mở được")

	var esc := InputEventAction.new()
	esc.action = &"ui_cancel"
	esc.pressed = true
	root.push_input(esc)
	await process_frame
	assert(ui.visible and paused, "Esc phải mở menu + pause")

	assert(ui._slots.has(&"open_map") and ui._slots.has(&"dash"), "thiếu dòng phím")
	ui._start_wait(&"dash", 1)
	var k := InputEventKey.new()
	k.physical_keycode = KEY_F
	k.pressed = true
	root.push_input(k)
	await process_frame
	assert(ui._wait.is_empty() and TWFSettings.get_slot(&"dash", 1) != null, "chưa gán được phím")
	assert(ui.bind_msg.text.begins_with("Phím F đang trùng"), "phải báo trùng: " + ui.bind_msg.text)
	TWFSettings.reset_keybinds()
	ui._refresh_binds()

	var shot := ""
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		shot = args[0]
	if shot != "":
		for tab in ["audio", "ctrl"]:
			ui._show_tab(ui.TAB_AUDIO if tab == "audio" else ui.TAB_CTRL)
			for i in 20: await process_frame
			root.get_texture().get_image().save_png(shot + "_" + tab + ".png")
		ui._open_modal()
		for i in 5: await process_frame
		root.get_texture().get_image().save_png(shot + "_modal.png")
		ui._close_modal()

	root.push_input(esc)
	await process_frame
	await create_timer(0.3).timeout
	assert(not ui.visible and not paused, "Esc phải đóng menu + bỏ pause")
	print("game_settings_check: OK")
	quit()
