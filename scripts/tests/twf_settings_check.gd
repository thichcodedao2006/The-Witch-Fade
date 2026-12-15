## Self-check đổi phím: godot --headless -s res://scripts/tests/twf_settings_check.gd
## Không ghi user://settings.cfg (không gọi save_settings).
extends SceneTree

func _init() -> void:
	TWFSettings.apply_keybinds()                 # tạo EXTRA_ACTIONS
	var acts := TWFSettings.rebindable_actions()
	assert(&"dash" in acts and &"open_book" in acts and &"open_map" in acts, "thiếu action")
	assert(not acts.any(func(a): return String(a).begins_with("ui_")), "lọt ui_*")
	assert(TWFSettings.event_text(TWFSettings.get_slot(&"open_book", 0)) == "Tab", "open_book mặc định phải là Tab")
	assert(TWFSettings.event_text(TWFSettings.get_slot(&"open_map", 0)) == "M", "open_map mặc định phải là M")
	assert(TWFSettings.event_text(TWFSettings.get_slot(&"skill_1", 0)) == "Q", "skill_1 mặc định phải là Q")
	assert(TWFSettings.event_text(TWFSettings.get_slot(&"skill_2", 0)) == "E", "skill_2 mặc định phải là E")
	assert(TWFSettings.event_text(TWFSettings.get_slot(&"skill_3", 0)) == "R", "skill_3 mặc định phải là R")
	assert(TWFSettings.event_text(TWFSettings.get_slot(&"skill_4", 0)) == "C", "skill_4 mặc định phải là C")
	assert(TWFSettings.event_text(TWFSettings.get_slot(&"item_1", 0)) == "1", "item_1 mặc định phải là 1")
	assert(TWFSettings.event_text(TWFSettings.get_slot(&"item_2", 0)) == "2", "item_2 mặc định phải là 2")

	var f := InputEventKey.new()
	f.physical_keycode = KEY_F                   # mặc định của interact
	f.pressed = true

	TWFSettings.set_slot(&"dash", 1, f)
	assert(TWFSettings.get_slot(&"dash", 1).is_match(f), "ô phụ của dash chưa nhận F")
	assert(InputMap.action_has_event(&"interact", f), "interact không được mất F")
	var c := TWFSettings.conflicts()
	assert(c.has("F") and &"dash" in c["F"] and &"interact" in c["F"], "phải báo trùng F")

	TWFSettings.set_slot(&"dash", 0, f)          # F đã ở ô phụ: dời lên ô chính, không nhân đôi
	assert(InputMap.action_get_events(&"dash").filter(func(e): return e.is_match(f)).size() == 1, "F bị nhân đôi")

	TWFSettings.set_slot(&"dash", 0, null)
	assert(not InputMap.action_has_event(&"dash", f), "xoá ô không ăn")

	TWFSettings.reset_keybinds()
	assert(TWFSettings.conflicts().is_empty(), "mặc định không được trùng: %s" % TWFSettings.conflicts())
	print("twf_settings_check: OK")
	quit()
