extends SceneTree
# Chạy: godot --headless --path . -s res://scripts/tests/shop_ui_check.gd
# Kiểm tra UI tiệm: bày hàng theo độ hiếm, lọc, lật trang, giá đỏ, hết hàng, số lượng, xác nhận mua, bàn phím.
const SCENE := "res://ui/scenes/shop/shop_ui.tscn"
var _fails := 0
var _ui: Control
var _buys: Array = []
var _closed := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, msg: String) -> void:
	print("PASS " if ok else "FAIL ", msg)
	_fails += 0 if ok else 1


func _eq(id: String, slot: String, rarity: String, price: int, more := {}) -> Dictionary:
	var e := {"id": id, "name": id, "icon": null, "is_equipment": true, "slot": slot, "slot_name": slot, "rarity": rarity, "level": 1, "req_level": 1,
		"price": price, "max_stock": 1, "remaining_stock": 1, "sold_out": false, "owned": false, "level_ok": true, "can_afford": price <= 100,
		"lines": ["+1"], "lore": "x", "compare_name": "", "compare_lines": [["+1", true], ["−1", false]]}
	e.merge(more, true)
	return e


func _potion(id: String, price: int, left: int) -> Dictionary:
	return {"id": id, "name": id, "icon": null, "is_equipment": false, "category_name": "Tiêu hao", "price": price, "max_stock": 10,
		"remaining_stock": left, "sold_out": left == 0, "level_ok": true, "can_afford": price <= 100, "lines": ["Hồi máu"], "lore": ""}


func _ids() -> Array:
	return _ui._visible_cards().map(func(c: Node) -> String: return c.entry_data.id)


func _card(id: String) -> Node:
	return _ui._visible_cards().filter(func(c: Node) -> bool: return c.entry_data.id == id)[0]


func _key(action: StringName) -> void:
	for down in [true, false]:
		var e := InputEventAction.new()
		e.action = action
		e.pressed = down
		root.push_input(e)
	await process_frame


func _focused() -> Control:
	return root.gui_get_focus_owner()


func _show(gold: int, entries: Array) -> void:
	_ui.open_panel()
	_ui.set_data({"shop_name": "Tiệm Thử", "gold": gold, "player_level": 1, "entries": entries})
	await process_frame
	await process_frame


func _run() -> void:
	root.size = Vector2i(1920, 1080)
	_ui = (load(SCENE) as PackedScene).instantiate()
	root.add_child(_ui)
	_ui.buy_requested.connect(func(id: String, equip: bool, n: int) -> void: _buys.append([id, equip, n]))
	_ui.closed.connect(func() -> void: _closed += 1)
	var goods := [_potion("binh", 30, 5), _potion("binh_het", 30, 0), _eq("mu", "head", "common", 40), _eq("ao", "chest", "rare", 160),
		_eq("nhan", "ring", "epic", 50, {"level_ok": false, "req_level": 3}), _eq("day", "amulet", "legendary", 90, {"sold_out": true, "remaining_stock": 0, "owned": true})]
	await _show(100, goods)

	_check(_ids() == ["day", "nhan", "ao", "mu", "binh", "binh_het"], "món hiếm đứng trước, tiêu hao đứng sau %s" % [_ids()])
	_check(_ui._selected_id == "nhan", "mở tiệm chọn món đầu tiên còn hàng (%s)" % _ui._selected_id)
	_check(_card("day").disabled and _card("day").focus_mode == Control.FOCUS_NONE and _card("day").ribbon.visible, "món hết hàng có nhãn nghiêng, không chọn được")
	_check(_card("day").owned_badge.visible and not _card("binh_het").owned_badge.visible, "nhãn Đã có chỉ ở trang bị đã mua")
	_check(_card("ao").price_label.get_theme_color("font_color") == Color("#c01f16") and _card("mu").price_label.get_theme_color("font_color") != Color("#c01f16"), "thiếu vàng thì giá màu đỏ")
	_check(_card("nhan").lock_badge.visible and not _card("mu").lock_badge.visible, "nhãn cấp chỉ hiện khi chưa đủ cấp")
	_check(_card("binh").stock_badge.visible and not _card("mu").stock_badge.visible, "số còn lại chỉ hiện ở món bán nhiều cái")
	_check(_ui.buy_btn.disabled and _ui.status_label.text.contains("cấp 3"), "chưa đủ cấp thì khóa nút mua và nói lý do")

	_card("ao").pressed.emit()
	_check(_ui.buy_btn.disabled and _ui.status_label.text.contains("Không đủ vàng"), "thiếu vàng vẫn xem được, nút mua khóa")
	_card("binh").pressed.emit()
	_ui.qty_max_btn.pressed.emit()
	_check(_ui._buy_qty == 3 and _ui.action_price.text.begins_with("90"), "Tối đa theo số vàng (×%d, %s)" % [_ui._buy_qty, _ui.action_price.text])
	_ui.qty_minus_btn.pressed.emit()
	_ui.buy_btn.pressed.emit()
	_check(_ui.confirm_overlay.visible and _buys.is_empty(), "bấm Mua thì hỏi lại trước")
	_ui.confirm_ok.pressed.emit()
	_check(_buys == [["binh", false, 2]], "xác nhận gửi đúng món và số lượng %s" % [_buys])
	_ui.show_notice("Đã mua binh ×2.")
	_check(_ui.status_label.text == "Đã mua binh ×2.", "báo mua hàng ngay trong tiệm")

	# Mua hết món đang chọn thì chuyển sang món kế bên còn hàng.
	_card("mu").pressed.emit()
	goods[2].merge({"sold_out": true, "remaining_stock": 0, "owned": true}, true)
	_ui.set_data({"shop_name": "Tiệm Thử", "gold": 60, "player_level": 1, "entries": goods})
	_check(_ui._selected_id == "binh", "món vừa hết thì chọn món kế bên (%s)" % _ui._selected_id)

	_ui._on_filter_pressed("ring")
	_check(_ids() == ["nhan"], "lọc nhẫn")
	_ui._on_filter_pressed("consumable")
	_check(_ids() == ["binh", "binh_het"], "lọc tiêu hao")
	_ui._on_filter_pressed("gloves")
	_check(_ids().is_empty() and _ui.empty_label.visible and not _ui.buy_box.visible, "mục trống báo rõ")
	_ui._on_filter_pressed("amulet")
	_check(_ids() == ["day"] and _ui.lore_label.text.contains("đã hết hàng") and not _ui.buy_box.visible, "mục chỉ còn món hết hàng báo rõ")

	# Thẻ tên cao theo số dòng: tên dài rồi đổi về tên ngắn thì phải thấp lại.
	_ui._on_filter_pressed("ring")
	goods[4]["name"] = "Nhẫn Tinh Linh Cổ Thụ Ngàn Năm Của Rừng"
	_ui._rebuild_shelves()
	for i in 3:
		await process_frame
	var tall: float = _card("nhan").tag.size.y
	goods[4]["name"] = "Nhẫn"
	_ui._rebuild_shelves()
	for i in 3:
		await process_frame
	_check(tall > 80.0 and _card("nhan").tag.size == Vector2(276, 66), "thẻ tên cao thấp theo tên (%d → %d)" % [tall, _card("nhan").tag.size.y])

	# Bàn phím, 13 món: trang 1 có hai kệ đủ năm món.
	_buys.clear()
	var many: Array = []
	for i in 13:
		many.append(_eq("m%d" % i, "head", "common", 10, {"sold_out": i == 1, "remaining_stock": 0 if i == 1 else 1}))
	await _show(100, many)
	_check(_ids().size() == 10 and _ui.pager.visible and _ui.page_label.text == "1/2", "quá 10 món thì lật trang")
	await _key(&"ui_right")
	_check(_ui._selected_id == "m2", "mũi tên bỏ qua món hết hàng (%s)" % _ui._selected_id)
	_check(_focused().focus_ring.visible, "món đang đứng có viền")
	await _key(&"ui_down")
	_check(_ui._selected_id == "m7", "mũi tên xuống sang món ngay bên dưới (%s)" % _ui._selected_id)
	for i in 3:
		await _key(&"ui_right")
	_check(_ui.page_label.text == "2/2" and _ui._selected_id == "m10", "đi quá mép phải thì sang trang (%s)" % _ui._selected_id)
	await _key(&"ui_up")
	_check(_ui.filter_bar.is_ancestor_of(_focused()) and _ui.filter_tip.visible and _ui.filter_tip_label.text == "Tất cả", "lên trên là bộ lọc, có hiện tên")
	await _key(&"ui_down")
	await _key(&"ui_down")
	_check(_focused() == _ui.buy_btn, "xuống dưới là nút Mua")
	await _key(&"ui_right")
	_check(_focused() == _ui.buy_equip_btn, "sang phải là Mua & Mặc")
	await _key(&"ui_up")
	await _key(&"ui_accept")
	_check(_ui.confirm_overlay.visible and _focused() == _ui.confirm_ok, "Enter trên món thì hỏi mua")
	await _key(&"ui_cancel")
	_check(not _ui.confirm_overlay.visible and _closed == 0, "Esc đóng hộp hỏi trước")
	await _key(&"ui_accept")
	await _key(&"ui_accept")
	_check(_buys == [["m10", false, 1]], "Enter hai lần là mua đúng món đang đứng %s" % [_buys])
	await _key(&"ui_cancel")
	_check(_closed == 1, "Esc đóng tiệm")

	print("RESULT fails=%d" % _fails)
	quit(_fails)
