extends Node
## Các bước thử của touch_controls_check.gd (tách riêng để dùng được autoload và class của game).

const LEVEL := "res://levels/test/wolf_test.tscn"
## Chiêu gắn vào 4 ô để thử, ô cuối là tối thượng.
const TEST_SKILLS: Array[StringName] = [&"HOA-01", &"MOC-02", &"HOA-03", &"HOA-09"]
## Bỏ qua hướng dẫn lần đầu mở sổ, kẻo nó che các trang cần thử.
const DONE_TUTORIALS: Array[String] = ["tutorial.book_inventory", "tutorial.book_skills", "tutorial.book_journal"]
const FINGER_MOVE := 0
const FINGER_ACT := 1

var _fails := 0
var _hud: TWFHud
var _touch: TWFTouchControls
var _shot_dir := ""


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_run.call_deferred()


func _check(ok: bool, msg: String) -> void:
	if ok:
		print("PASS ", msg)
	else:
		_fails += 1
		print("FAIL ", msg)


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	_shot_dir = args[0] if not args.is_empty() else ""
	get_tree().change_scene_to_file(LEVEL)
	for flag: String in DONE_TUTORIALS:
		WorldState.set_flag(flag, true)
	await _frames(20)
	var help := get_tree().root.find_child("Help", true, false) as Label
	if help:
		help.visible = false                 # chữ hướng dẫn của cảnh thử che mất nút
	_hud = get_tree().root.find_child("HUD", true, false) as TWFHud
	_touch = _hud.get_node("TouchControls") as TWFTouchControls

	_equip_test_skills()
	await _frames(2)
	var before := _block_rects()
	_check(not _touch.visible and Input.emulate_mouse_from_touch, "chưa chạm: HUD phím chuột giữ nguyên")

	_finger(Vector2(240, 60), true, FINGER_ACT)
	_finger(Vector2(240, 60), false, FINGER_ACT)
	await _frames(6)
	_check(TWFTouch.is_active() and _touch.play.is_visible_in_tree(), "chạm màn hình: hiện nút cảm ứng")
	_check(not _hud.skills.visible, "thanh kỹ năng bản máy tính ẩn đi")
	_check(not Input.emulate_mouse_from_touch, "đang chơi: chạm không thành bấm chuột")
	await _shot("1_choi")

	await _check_move()
	await _check_skills()
	await _check_swap()
	await _check_panels()

	var key := InputEventKey.new()
	key.physical_keycode = KEY_F12
	key.pressed = true
	Input.parse_input_event(key)
	await _frames(4)
	_check(not TWFTouch.is_active() and not _touch.visible, "bấm phím: về lại HUD phím chuột")
	_check(_block_rects() == before, "các khối HUD về đúng chỗ cũ")
	_check(Input.emulate_mouse_from_touch, "bật lại giả lập chuột")
	print("RESULT fails=", _fails)
	get_tree().quit(1 if _fails > 0 else 0)


func _check_move() -> void:
	var stick := _center(_touch.joystick)
	var unit := _touch.get_global_transform_with_canvas().get_scale().x
	var player := _hud.skills.caster.get_parent() as PlayerCharacter
	var from := player.global_position
	_finger(stick, true, FINGER_MOVE)
	_drag(stick + Vector2(60, 0) * unit, FINGER_MOVE)
	await _frames(20)
	_check(player.global_position.x > from.x + 0.1, "đẩy cần sang phải: nhân vật đi sang phải")
	_check(not Input.is_action_pressed(&"sprint"), "đẩy vừa: chưa chạy")
	_drag(stick + Vector2(150, 0) * unit, FINGER_MOVE)
	await _frames(3)
	_check(Input.is_action_pressed(&"sprint"), "đẩy sát viền: chạy")

	_finger(_center(_touch.attack), true, FINGER_ACT)
	await _frames(3)
	_check(Input.is_action_pressed(&"attack") and Input.is_action_pressed(&"right"), "vừa chạy vừa đánh bằng hai ngón")
	await _shot("2_vua_chay_vua_danh")
	_finger(_center(_touch.attack), false, FINGER_ACT)
	_finger(stick, false, FINGER_MOVE)
	await _frames(3)
	_check(not Input.is_action_pressed(&"attack") and not Input.is_action_pressed(&"right")
		and not Input.is_action_pressed(&"sprint"), "nhả tay: dừng hết")


func _check_skills() -> void:
	var caster := _hud.skills.caster
	var index := _aimed_skill_index(caster)
	if index == -1:
		_check(false, "cảnh thử cần một chiêu phải ngắm")
		return
	var button := _touch.skill_buttons[index]
	var data := button.data
	var origin := (caster.get_parent() as Node3D).global_position
	var pos := _center(button)
	var unit := _touch.get_global_transform_with_canvas().get_scale().x
	await _until_ready(caster, data)

	_finger(pos, true, FINGER_ACT)
	await _frames(3)
	_drag(pos + Vector2(-150, 0) * unit, FINGER_ACT)
	await _frames(4)
	_check(caster.is_aiming(), "giữ nút chiêu: đang ngắm")
	var to: Vector3 = caster.peek_aim(data).dir
	_check(to.x < -0.9, "kéo sang trái: ngắm sang trái")
	_check(_touch.cancel_zone.visible, "đang ngắm: hiện vòng hủy")
	await _shot("3_ngam_chieu")
	_drag(_center(_touch.cancel_zone), FINGER_ACT)
	await _frames(12)
	_check(_touch.cancel_zone.hot, "ngón vào vòng hủy: vòng đổi màu")
	await _shot("4_huy_chieu")
	_finger(_center(_touch.cancel_zone), false, FINGER_ACT)
	await _frames(4)
	_check(not caster.is_aiming() and caster.get_cooldown_left(data) <= 0.0, "thả trong vòng hủy: không ra chiêu")

	_finger(pos, true, FINGER_ACT)
	await _frames(3)
	_check(caster.aim_point_override != null, "chỉ chạm: tự ngắm")
	var enemy := _touch.aim._nearest_enemy(origin)
	if enemy:
		var want := enemy.global_position - (caster.get_parent() as Node3D).global_position
		want.y = 0.0
		_check(caster.peek_aim(data).dir.dot(want.normalized()) > 0.98, "tự ngắm trúng quái gần nhất")
	_finger(pos, false, FINGER_ACT)
	await _frames(4)
	_check(caster.get_cooldown_left(data) > 0.0, "nhả tay: ra chiêu")
	await _shot("5_hoi_chieu")


func _check_swap() -> void:
	var caster := _hud.skills.caster
	var old := caster.basic.skill_id
	var pos := _center(_touch.swap)
	_finger(pos, true, FINGER_ACT)
	_finger(pos, false, FINGER_ACT)
	await _frames(4)
	_check(caster.basic.skill_id != old, "chạm cầu nhỏ: đổi hệ")
	_finger(pos, true, FINGER_ACT)
	await get_tree().create_timer(1.2).timeout
	_finger(pos, false, FINGER_ACT)
	await _frames(2)
	_check(_touch.wheel.is_open, "giữ cầu nhỏ: mở vòng Ngũ hành")
	await _shot("6_vong_he")
	var el := _touch.wheel.ORDER.find("moc" if caster.basic.data.element == Constants.Element.HOA else "hoa")
	var current := caster.basic.skill_id
	var slot := _touch.wheel.get_global_transform_with_canvas() * _touch.wheel._slot_center(el)
	_finger(slot, true, FINGER_ACT)
	_finger(slot, false, FINGER_ACT)
	await _frames(4)
	_check(caster.basic.skill_id != current and not _touch.wheel.is_open, "chọn hệ trên vòng: đổi và đóng vòng")
	await get_tree().create_timer(0.3).timeout


func _check_panels() -> void:
	var settings := _touch.game_settings
	await _tap(_center(_touch.settings_button))
	_check(settings.visible, "nút ba gạch: mở Cài đặt")
	_check(Input.emulate_mouse_from_touch, "đang mở bảng: chạm bấm được nút như chuột")
	await get_tree().create_timer(0.4).timeout
	await _shot("7_cai_dat")
	await _tap(_center(_touch.close_button))
	await get_tree().create_timer(0.4).timeout
	_check(not settings.visible, "nút Đóng: đóng Cài đặt")

	await _tap(_center(_hud.book_button))
	await get_tree().create_timer(2.0).timeout
	_check(_hud.book.is_open(), "chạm cuốn sách: mở Sổ")
	await _shot("8_tui_do")
	await _tap(_center(_touch.close_button))
	await get_tree().create_timer(1.2).timeout
	_check(not _hud.book.is_open(), "nút Đóng: đóng Sổ")

	if _hud.minimap.is_visible_in_tree() and _hud.minimap.map_texture:
		await _tap(_center(_hud.minimap))
		_check(_hud.world_map.visible, "chạm bản đồ nhỏ: mở bản đồ lớn")
		var zoom: float = _hud.world_map._zoom
		await _tap(_center(_touch.zoom_in))
		_check(_hud.world_map._zoom > zoom, "nút +: phóng to bản đồ")
		await _shot("9_ban_do")
		await _tap(_center(_touch.close_button))
		_check(not _hud.world_map.visible, "nút Đóng: đóng bản đồ")
	await _frames(4)


# ---------------------------------------------------------------- tiện ích

func _equip_test_skills() -> void:
	var caster := _hud.skills.caster
	var inventory := caster.get_parent().get_node("SkillInventory") as SkillInventory
	for i in TEST_SKILLS.size():
		inventory.add_skill(TEST_SKILLS[i], &"test")
		var reason := caster.equip(i, TEST_SKILLS[i])
		if reason != &"":
			_check(false, "gắn chiêu thử %s: %s" % [TEST_SKILLS[i], reason])


func _frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame
		await get_tree().process_frame         # máy chậm chạy nhiều nhịp vật lý trong một khung hình


func _aimed_skill_index(caster: SkillCaster) -> int:
	for i in caster.equipped.size():
		var inst := caster.equipped[i]
		if inst and inst.data and inst.data.cast_mode == SkillData.CastMode.AIM_RELEASE:
			return i
	return -1


func _until_ready(caster: SkillCaster, data: SkillData) -> void:
	for i in 300:
		if caster.can_cast(data) == &"":
			return
		await get_tree().physics_frame


func _center(c: Control) -> Vector2:
	return c.get_global_transform_with_canvas() * (c.size * 0.5)


## Toạ độ viewport → toạ độ cửa sổ, đúng thứ hệ điều hành gửi vào.
func _to_window(pos: Vector2) -> Vector2:
	return get_tree().root.get_final_transform() * pos


func _finger(pos: Vector2, pressed: bool, index: int) -> void:
	var e := InputEventScreenTouch.new()
	e.index = index
	e.position = _to_window(pos)
	e.pressed = pressed
	Input.parse_input_event(e)


func _drag(pos: Vector2, index: int) -> void:
	var e := InputEventScreenDrag.new()
	e.index = index
	e.position = _to_window(pos)
	Input.parse_input_event(e)


func _tap(pos: Vector2) -> void:
	_finger(pos, true, FINGER_ACT)
	await _frames(3)
	_finger(pos, false, FINGER_ACT)
	await _frames(4)


func _block_rects() -> Array[Rect2]:
	var out: Array[Rect2] = []
	for path in ["PlayerFrame", "QuestTracker", "Minimap", "BookButton", "QuickItems", "ConsumableSlot", "BossBar", "ToastStack"]:
		var c := _hud.get_node("Root/" + path) as Control
		out.append(Rect2(c.position, c.size * c.scale))
	return out


func _shot(shot_name: String) -> void:
	if _shot_dir == "":
		return
	await RenderingServer.frame_post_draw
	get_tree().root.get_texture().get_image().save_png("%s/%s.png" % [_shot_dir, shot_name])
