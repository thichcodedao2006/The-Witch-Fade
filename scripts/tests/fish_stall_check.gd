extends SceneTree
# Chạy: godot --headless --path . -s res://scripts/tests/fish_stall_check.gd
# Kiểm tra sạp thu mua cá: luật giá, chỗ giá đủ, giữ cá nhiệm vụ, giao diện, hộp hỏi lại, bàn phím.
const SCENE := "res://ui/scenes/shop/fish_stall_ui.tscn"
const DATA := "res://resources/shops/moc_fish_stall.tres"
const PRICES := {"ca_moc_linh": 120, "ca_loc_bac": 45, "ca_chep_rung": 18, "ca_ro_suoi": 15}
var _fails := 0
var _ui: Control
var _orders: Array = []
var _closed := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, msg: String) -> void:
	print("PASS " if ok else "FAIL ", msg)
	_fails += 0 if ok else 1


## have / held / known theo thứ tự Mộc Linh, Lóc Bạc, Chép Rừng, Rô Suối.
func _entries(have: Array, held := [0, 0, 0, 0], known := [true, true, true, true]) -> Array:
	var out: Array = []
	var ids := PRICES.keys()
	for i in ids.size():
		var price: int = PRICES[ids[i]]
		out.append({"id": ids[i], "name": ids[i], "icon": null, "rarity": [2, 1, 0, 0][i], "rarity_name": "x", "lore": "x",
			"price": price, "low_price": price / 2, "have": have[i], "held": mini(held[i], have[i]), "free": maxi(0, have[i] - held[i]),
			"quest": "Câu cá" if held[i] > 0 else "", "known": known[i]})
	return out


func _show(have: Array, slots := 10, held := [0, 0, 0, 0], known := [true, true, true, true]) -> void:
	_ui.open_panel()
	_ui.set_data({"stall_name": "Sạp Thử", "gold": 100, "slots_left": slots, "slots_max": 10, "refill_text": "x", "entries": _entries(have, held, known)})
	await process_frame
	await process_frame


func _key(action: StringName) -> void:
	for down in [true, false]:
		var e := InputEventAction.new()
		e.action = action
		e.pressed = down
		root.push_input(e)
	await process_frame


func _focused() -> Control:
	return root.gui_get_focus_owner()


func _run() -> void:
	root.size = Vector2i(1920, 1080)
	_check_rules()
	_ui = (load(SCENE) as PackedScene).instantiate()
	root.add_child(_ui)
	_ui.sell_requested.connect(func(o: Dictionary) -> void: _orders.append(o))
	_ui.closed.connect(func() -> void: _closed += 1)
	await _check_trays()
	await _check_selling()
	await _check_keyboard()
	print("RESULT fails=%d" % _fails)
	quit(_fails)


func _check_rules() -> void:
	var data: Resource = load(DATA)
	var rule: Script = data.get_script()
	var db: Node = root.get_node("ItemDB")
	var world: Node = root.get_node("WorldState")
	var ids: Array = data.pool.entries.map(func(f: Resource) -> String: return String(f.item_id))
	_check(ids.size() == 4 and ids.all(func(id: String) -> bool: return db.get_item(StringName(id)).value == PRICES[id]), "sạp mua đủ bốn loài, giá lấy từ dữ liệu cá")
	_check([120, 45, 18, 15].map(data.low_price) == [60, 22, 9, 7], "nửa giá làm tròn xuống")
	_check(rule.quote(15, 7, 3, 10) == 45 and rule.quote(15, 7, 3, 1) == 29 and rule.quote(15, 7, 3, 0) == 21, "từ con hết chỗ thì tính nửa giá")
	var plan: Array = rule.plan_all(_entries([1, 3, 2, 4], [0, 0, 0, 2]), 2)
	_check(plan.map(func(p: Dictionary) -> Array: return [p.entry.id, p.count, p.gold]) == [["ca_moc_linh", 1, 120], ["ca_loc_bac", 3, 89], ["ca_chep_rung", 2, 18], ["ca_ro_suoi", 2, 14]],
		"bán hết: cá đắt được giá đủ trước, chừa cá nhiệm vụ")
	world.reset()
	data.use_slots(7)
	data.use_slots(7)
	_check(data.slots_left() == 0 and data.slots_used() == 10, "chỗ giá đủ không âm")
	data.free_slot()
	_check(data.slots_left() == 1, "chơi thêm thì trống một chỗ")
	world.reset()
	data.free_slot()
	_check(data.slots_left() == 10, "không vượt quá số chỗ của sạp")


func _check_trays() -> void:
	await _show([1, 0, 3, 5], 10, [0, 0, 0, 2], [true, false, true, true])
	_check(_ui._selected_id == "ca_moc_linh", "mở sạp chọn loài đầu tiên có cá")
	var unknown: Node = _ui.trays[1]
	_check(unknown.name_label.text == "???" and unknown.disabled and unknown.focus_mode == Control.FOCUS_NONE, "loài chưa từng câu giấu tên, không chọn được")
	_check(_ui.trays[2].fishes.filter(func(f: Control) -> bool: return f.visible).size() == 3 and _ui.trays[3].count_label.text == "×5", "vẽ tối đa ba con, nhãn ghi số thật")
	_check(_ui.trays[3].quest_badge.visible and _ui.trays[3].quest_label.text.contains("2") and not _ui.trays[0].quest_badge.visible, "nhãn giữ cá cho nhiệm vụ")
	_check(_ui.gauge_label.text.contains("10 con"), "thước ghi số con còn mua giá đủ")
	await _show([0, 0, 1, 2], 0)
	_check(_ui.gauge_label.text.contains("nửa giá") and _ui.trays[3].old_price.visible and _ui.trays[3].price_label.text == "7", "sạp đầy thì khay ghi nửa giá")
	await _show([0, 0, 0, 0])
	_check(_ui.sell_btn.disabled and _ui.sell_all_btn.disabled and _ui.detail_name.text == "Túi chưa có cá", "túi không có cá thì khóa hai nút bán")


func _check_selling() -> void:
	await _show([1, 2, 3, 4], 2, [1, 0, 0, 0])
	_check(_ui._selected_id == "ca_loc_bac", "mở sạp bỏ qua loài đang giữ hết cho nhiệm vụ")
	_ui.trays[0].pressed.emit()
	_check(_ui.sell_btn.disabled and _ui.status_label.text.contains("đang giữ cho nhiệm vụ") and not _ui.sell_all_btn.disabled, "cá giữ cho nhiệm vụ thì không bán được")
	_ui.trays[3].pressed.emit()
	_ui.qty_max_btn.pressed.emit()
	_check(_ui.total_label.text == "44 vàng" and _ui.status_label.text == "2 con giá đủ, 2 con nửa giá", "tiền tính đúng khi quá chỗ giá đủ (%s)" % _ui.total_label.text)
	_ui.qty_minus_btn.pressed.emit()
	_ui.sell_btn.pressed.emit()
	_check(_orders == [{"ca_ro_suoi": 3}] and not _ui.confirm_overlay.visible, "cá Thường bán ngay %s" % [_orders])
	_orders.clear()
	_ui.trays[1].pressed.emit()
	_ui.sell_btn.pressed.emit()
	_check(_ui.confirm_overlay.visible and _orders.is_empty() and _ui.confirm_total.text == "Nhận 45 vàng.", "cá Hiếm hỏi lại trước")
	_ui.confirm_cancel.pressed.emit()
	_check(_orders.is_empty() and not _ui.confirm_overlay.visible, "Hủy thì không bán")
	_ui.sell_all_btn.pressed.emit()
	_check(_ui.confirm_overlay.visible and _ui.confirm_rows.filter(func(r: Control) -> bool: return r.visible).size() == 3 and _ui.confirm_note.text.contains("1 con"), "Bán hết hỏi lại, ghi từng loài và số cá chừa lại")
	_ui.confirm_ok.pressed.emit()
	_check(_orders == [{"ca_loc_bac": 2, "ca_chep_rung": 3, "ca_ro_suoi": 4}], "Bán hết gửi đúng số cá %s" % [_orders])
	_orders.clear()
	_ui.show_notice("Đã bán.")
	_check(_ui.status_label.text == "Đã bán.", "báo bán cá ngay trong sạp")
	_ui.trays[3].pressed.emit()
	_ui.set_data({"stall_name": "x", "gold": 1, "slots_left": 5, "slots_max": 10, "refill_text": "x", "entries": _entries([0, 0, 2, 0])})
	_check(_ui._selected_id == "ca_chep_rung", "bán hết loài đang chọn thì sang loài còn cá")


func _check_keyboard() -> void:
	await _show([0, 2, 1, 4])
	await _key(&"ui_right")
	await _key(&"ui_right")
	_check(_ui._selected_id == "ca_ro_suoi" and _focused() == _ui.trays[3], "mũi tên đi qua các khay (%s)" % _ui._selected_id)
	await _key(&"ui_accept")
	_check(_orders == [{"ca_ro_suoi": 1}], "Enter trên khay là bán một con %s" % [_orders])
	_orders.clear()
	await _key(&"ui_down")
	_check(_ui.qty_box.is_ancestor_of(_focused()), "xuống dưới là hàng số lượng")
	await _key(&"ui_down")
	_check(_focused() == _ui.sell_btn, "xuống nữa là nút Bán")
	await _key(&"ui_right")
	_check(_focused() == _ui.sell_all_btn, "sang phải là Bán hết cá")
	await _key(&"ui_accept")
	_check(_ui.confirm_overlay.visible and _focused() == _ui.confirm_ok, "Enter thì hỏi lại, đứng ở nút Bán")
	await _key(&"ui_cancel")
	_check(not _ui.confirm_overlay.visible and _closed == 0 and _orders.is_empty(), "Esc đóng hộp hỏi trước")
	await _key(&"ui_up")
	_check(_focused() == _ui.close_btn, "lên trên là nút Đóng")
	await _key(&"ui_cancel")
	_check(_closed == 1, "Esc đóng sạp")
