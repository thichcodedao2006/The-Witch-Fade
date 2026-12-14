## Giao diện Cửa Hàng Trang Bị (nửa phải màn hình, chừa nửa trái cho camera quay trước shop).
## Không gọi trực tiếp autoload gameplay — nhận dữ liệu qua set_data(d) và phát signal lên ShopBinder.
## d = {
##   shop_name: String,
##   gold: int,
##   player_level: int,
##   entries: [ { id, name, category, category_name, is_equipment, slot, slot_name, rarity,
##                level, req_level, upgrade, icon, price, remaining_stock, sold_out, owned,
##                equipped, level_ok, can_afford, lines, lore, compare_name, compare_lines } ]
## }
extends Control
class_name TWFShopUI
const _FONT_BOLD := preload("res://ui/theme/font_body_fira_700.tres")

signal buy_requested(item_id: String, equip_now: bool, quantity: int)
signal closed

const CARD_SCENE := preload("res://ui/scenes/shop/shop_item_card.tscn")
const RARITY_META := {
	"common": ["Thường", "#4a4540"],
	"rare": ["Hiếm", "#24466c"],
	"epic": ["Sử thi", "#4a2e75"],
	"legendary": ["Huyền thoại", "#6e450a"],
}
const INK := Color("#1a120e")
const INK_MUTED := Color("#5b4c3d")
const UP := Color("#24491b")
const DOWN := Color("#8b1e16")

@onready var panel: PanelContainer = $Drawer
@onready var title_label: Label = $Drawer/Margin/RootVBox/Header/Title
@onready var gold_label: Label = $Drawer/Margin/RootVBox/Header/GoldPill/Margin/Row/Amount
@onready var close_btn: Button = $Drawer/Margin/RootVBox/Header/CloseBtn
@onready var filter_bar: HBoxContainer = $Drawer/Margin/RootVBox/Filters
@onready var grid: GridContainer = $Drawer/Margin/RootVBox/CatalogScroll/Grid
@onready var empty_label: Label = $Drawer/Margin/RootVBox/EmptyLabel

@onready var detail_box: PanelContainer = $Drawer/Margin/RootVBox/DetailPanel
@onready var detail_empty: Label = $Drawer/Margin/RootVBox/DetailPanel/Margin/EmptyHint
@onready var detail_content: VBoxContainer = $Drawer/Margin/RootVBox/DetailPanel/Margin/Content
@onready var detail_slot: TWFItemSlot = $Drawer/Margin/RootVBox/DetailPanel/Margin/Content/TopRow/Icon
@onready var detail_top_row: HBoxContainer = $Drawer/Margin/RootVBox/DetailPanel/Margin/Content/TopRow
@onready var detail_name: Label = $Drawer/Margin/RootVBox/DetailPanel/Margin/Content/TopRow/TitleCol/Name
@onready var detail_kind: Label = $Drawer/Margin/RootVBox/DetailPanel/Margin/Content/TopRow/TitleCol/Kind
@onready var detail_req: Label = $Drawer/Margin/RootVBox/DetailPanel/Margin/Content/TopRow/TitleCol/Req
@onready var stats_box: VBoxContainer = $Drawer/Margin/RootVBox/DetailPanel/Margin/Content/MidRow/StatsCol/StatsList
@onready var lore_label: Label = $Drawer/Margin/RootVBox/DetailPanel/Margin/Content/MidRow/StatsCol/Lore
@onready var compare_col: VBoxContainer = $Drawer/Margin/RootVBox/DetailPanel/Margin/Content/MidRow/CompareCol
@onready var compare_head: Label = $Drawer/Margin/RootVBox/DetailPanel/Margin/Content/MidRow/CompareCol/CompareHead
@onready var compare_box: VBoxContainer = $Drawer/Margin/RootVBox/DetailPanel/Margin/Content/MidRow/CompareCol/CompareList
@onready var footer_box: HBoxContainer = $Drawer/Margin/RootVBox/DetailPanel/Margin/Content/Footer
@onready var action_price: Label = $Drawer/Margin/RootVBox/DetailPanel/Margin/Content/Footer/PriceBox/Amount
@onready var action_warn: Label = $Drawer/Margin/RootVBox/DetailPanel/Margin/Content/Footer/Warning
@onready var buy_btn: Button = $Drawer/Margin/RootVBox/DetailPanel/Margin/Content/Footer/BuyBtn
@onready var buy_equip_btn: Button = $Drawer/Margin/RootVBox/DetailPanel/Margin/Content/Footer/BuyEquipBtn

@onready var confirm_overlay: Control = $ConfirmOverlay
@onready var confirm_body: Label = $ConfirmOverlay/Dialog/Margin/VBox/Body
@onready var confirm_cancel: Button = $ConfirmOverlay/Dialog/Margin/VBox/Buttons/CancelBtn
@onready var confirm_ok: Button = $ConfirmOverlay/Dialog/Margin/VBox/Buttons/ConfirmBtn

var _data: Dictionary = {}
var _filter_key := "all"
var _selected_id := ""
var _buy_qty := 1
var _pending_buy_id := ""
var _pending_equip_now := false
var _pending_buy_qty := 1
var _slide_tween: Tween
var _stock_label: Label
var _qty_box: HBoxContainer
var _qty_minus_btn: Button
var _qty_value_label: Label
var _qty_plus_btn: Button
var _qty_max_btn: Button


func _ready() -> void:
	add_to_group(&"esc_menu_blocker")    # đang mở shop thì Esc không bật menu Cài đặt
	visible = false
	confirm_overlay.visible = false
	_build_stock_and_qty_controls()
	close_btn.pressed.connect(_request_close)
	buy_btn.pressed.connect(func(): _open_confirm(false))
	buy_equip_btn.pressed.connect(func(): _open_confirm(true))
	confirm_cancel.pressed.connect(_close_confirm)
	confirm_ok.pressed.connect(_confirm_purchase)
	for child in filter_bar.get_children():
		var btn := child as Button
		if btn:
			var key := String(btn.get_meta("filter", "all"))
			btn.toggle_mode = true
			btn.pressed.connect(_on_filter_pressed.bind(key))
			btn.set_pressed_no_signal(key == _filter_key)


func _build_stock_and_qty_controls() -> void:
	_stock_label = Label.new()
	_stock_label.name = "StockLabel"
	_stock_label.theme_type_variation = &"InkBodyBold"
	_stock_label.add_theme_font_size_override("font_size", 18)
	_stock_label.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	_stock_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	detail_top_row.add_child(_stock_label)

	_qty_box = HBoxContainer.new()
	_qty_box.name = "QtyBox"
	_qty_box.add_theme_constant_override("separation", 4)

	_qty_minus_btn = _make_bare_qty_button("−", func(): _change_qty(-1))
	_qty_box.add_child(_qty_minus_btn)

	_qty_value_label = Label.new()
	_qty_value_label.custom_minimum_size = Vector2(46, 46)
	_qty_value_label.theme_type_variation = &"InkTitleS"
	_qty_value_label.add_theme_font_size_override("font_size", 20)
	_qty_value_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_qty_value_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_qty_value_label.text = "×1"
	_qty_box.add_child(_qty_value_label)

	_qty_plus_btn = _make_bare_qty_button("+", func(): _change_qty(1))
	_qty_box.add_child(_qty_plus_btn)

	_qty_max_btn = Button.new()
	_qty_max_btn.text = "Tối đa"
	_qty_max_btn.custom_minimum_size = Vector2(88, 46)
	_qty_max_btn.focus_mode = Control.FOCUS_NONE
	_qty_max_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_qty_max_btn.add_theme_font_size_override("font_size", 17)
	_qty_max_btn.add_theme_font_override("font", _FONT_BOLD)
	_apply_pill_style(
		_qty_max_btn,
		Color(0.80, 0.66, 0.38, 0.95),
		Color(0.50, 0.36, 0.14, 0.95),
		Color(0.10, 0.07, 0.05, 1.0),
		Color(0.45, 0.38, 0.30, 0.45)
	)
	_qty_max_btn.pressed.connect(_set_qty_max)
	_qty_box.add_child(_qty_max_btn)

	_apply_pill_style(
		buy_btn,
		Color(0.24, 0.41, 0.22, 0.96),
		Color(0.68, 0.56, 0.28, 0.95),
		Color(0.98, 0.94, 0.84, 1.0),
		Color(0.52, 0.46, 0.40, 0.45)
	)

	footer_box.add_child(_qty_box)
	# Đặt cụm số lượng ngay trước nút Mua
	footer_box.move_child(_qty_box, buy_btn.get_index())


func _make_bare_qty_button(symbol: String, cb: Callable) -> Button:
	var btn := Button.new()
	btn.text = symbol
	btn.flat = true
	btn.custom_minimum_size = Vector2(36, 46)
	btn.focus_mode = Control.FOCUS_NONE
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	btn.add_theme_font_size_override("font_size", 27)
	var empty := StyleBoxEmpty.new()
	for st in ["normal", "hover", "pressed", "disabled", "focus"]:
		btn.add_theme_stylebox_override(st, empty)
	btn.add_theme_color_override("font_color", Color(0.10, 0.07, 0.05, 1.0))
	btn.add_theme_color_override("font_hover_color", Color(0.55, 0.13, 0.13, 1.0))
	btn.add_theme_color_override("font_pressed_color", Color(0.38, 0.08, 0.08, 1.0))
	btn.add_theme_color_override("font_disabled_color", Color(0.30, 0.24, 0.19, 0.32))
	btn.pressed.connect(cb)
	return btn


func _apply_pill_style(btn: Button, bg_col: Color, border_col: Color, font_col: Color, disabled_bg: Color) -> void:
	var normal := StyleBoxFlat.new()
	normal.bg_color = bg_col
	normal.border_color = border_col
	normal.set_border_width_all(2)
	normal.set_corner_radius_all(6)
	normal.content_margin_left = 12.0
	normal.content_margin_right = 12.0
	normal.content_margin_top = 4.0
	normal.content_margin_bottom = 4.0
	var hover := normal.duplicate() as StyleBoxFlat
	hover.bg_color = bg_col.lightened(0.12)
	var pressed := normal.duplicate() as StyleBoxFlat
	pressed.bg_color = bg_col.darkened(0.12)
	var disabled := normal.duplicate() as StyleBoxFlat
	disabled.bg_color = disabled_bg
	disabled.border_color = Color(border_col.r, border_col.g, border_col.b, 0.35)
	btn.add_theme_stylebox_override("normal", normal)
	btn.add_theme_stylebox_override("hover", hover)
	btn.add_theme_stylebox_override("pressed", pressed)
	btn.add_theme_stylebox_override("disabled", disabled)
	btn.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	btn.add_theme_color_override("font_color", font_col)
	btn.add_theme_color_override("font_hover_color", font_col.lightened(0.1))
	btn.add_theme_color_override("font_pressed_color", font_col)
	btn.add_theme_color_override("font_disabled_color", Color(0.25, 0.20, 0.16, 0.55))


func _max_buy_qty(e: Dictionary) -> int:
	if e.is_empty() or bool(e.get("sold_out", false)):
		return 0
	if bool(e.get("is_equipment", false)) and int(e.get("remaining_stock", 1)) == 1:
		return 1 if bool(e.get("can_afford", false)) else 0
	var price: int = int(e.get("price", 0))
	var gold: int = int(_data.get("gold", 0))
	var remaining: int = int(e.get("remaining_stock", -1))
	var max_afford: int = (gold / price) if price > 0 else 99
	if remaining >= 0:
		return maxi(0, mini(remaining, max_afford))
	return maxi(0, mini(99, max_afford))


func _change_qty(delta: int) -> void:
	var e := _find_selected()
	var max_q := maxi(1, _max_buy_qty(e))
	_buy_qty = clampi(_buy_qty + delta, 1, max_q)
	_refresh_qty_and_footer(e)


func _set_qty_max() -> void:
	var e := _find_selected()
	var max_q := maxi(1, _max_buy_qty(e))
	_buy_qty = max_q
	_refresh_qty_and_footer(e)


func open_panel() -> void:
	_filter_key = "all"
	_selected_id = ""
	_buy_qty = 1
	_close_confirm()
	for child in filter_bar.get_children():
		var btn := child as Button
		if btn:
			btn.set_pressed_no_signal(String(btn.get_meta("filter", "all")) == "all")
	visible = true
	if _slide_tween and _slide_tween.is_valid():
		_slide_tween.kill()
	modulate.a = 0.0
	_slide_tween = create_tween()
	_slide_tween.tween_property(self, "modulate:a", 1.0, 0.22).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


func close_panel() -> void:
	_close_confirm()
	if _slide_tween and _slide_tween.is_valid():
		_slide_tween.kill()
	visible = false
	modulate.a = 1.0


func set_data(d: Dictionary) -> void:
	_data = d
	title_label.text = String(d.get("shop_name", "Cửa Hàng Trang Bị"))
	gold_label.text = TWFUI.fmt_int(int(d.get("gold", 0)))
	_rebuild_grid()
	_refresh_detail()


func _on_filter_pressed(key: String) -> void:
	_filter_key = key
	for child in filter_bar.get_children():
		var btn := child as Button
		if btn:
			btn.set_pressed_no_signal(String(btn.get_meta("filter", "all")) == key)
	_rebuild_grid()
	_refresh_detail()


func _filtered_entries() -> Array:
	var all_entries: Array = _data.get("entries", [])
	if _filter_key == "all":
		return all_entries
	var out: Array = []
	for e in all_entries:
		if _filter_key == "consumable":
			if not bool(e.get("is_equipment", false)):
				out.append(e)
		elif bool(e.get("is_equipment", false)) and String(e.get("slot", "")) == _filter_key:
			out.append(e)
	return out


func _rebuild_grid() -> void:
	for c in grid.get_children():
		grid.remove_child(c)
		c.queue_free()

	var all_entries: Array = _data.get("entries", [])
	var items := _filtered_entries()
	if items.is_empty():
		empty_label.visible = true
		empty_label.text = "Cửa hàng hiện chưa có mặt hàng nào được bày bán." \
			if all_entries.is_empty() else "Không có mặt hàng nào thuộc mục này."
		_selected_id = ""
		return

	empty_label.visible = false
	var still_exists := false
	for e in items:
		if String(e.get("id", "")) == _selected_id:
			still_exists = true
			break
	if not still_exists:
		_selected_id = String(items[0].get("id", ""))
		_buy_qty = 1

	for e in items:
		var card := CARD_SCENE.instantiate() as TWFShopItemCard
		grid.add_child(card)
		var id := String(e.get("id", ""))
		card.setup(e, id == _selected_id)
		card.item_selected.connect(_on_card_selected)


func _on_card_selected(item_id: String) -> void:
	if _selected_id != item_id:
		_buy_qty = 1
	_selected_id = item_id
	for c in grid.get_children():
		var card := c as TWFShopItemCard
		if card:
			card.set_pressed_no_signal(String(card.entry_data.get("id", "")) == _selected_id)
	_refresh_detail()


func _find_selected() -> Dictionary:
	for e in _data.get("entries", []):
		if String(e.get("id", "")) == _selected_id:
			return e
	return {}


func _refresh_detail() -> void:
	var e := _find_selected()
	if e.is_empty():
		detail_content.visible = false
		detail_empty.visible = true
		return

	detail_empty.visible = false
	detail_content.visible = true
	detail_slot.setup(e)
	detail_name.text = String(e.get("name", ""))

	var is_eq: bool = bool(e.get("is_equipment", false))
	var player_lv: int = int(_data.get("player_level", 1))
	if is_eq:
		var rk := String(e.get("rarity", "common"))
		var rm: Array = RARITY_META.get(rk, RARITY_META["common"])
		detail_kind.text = "%s · %s · Cấp vật phẩm %d" % [
			rm[0],
			String(e.get("slot_name", "")),
			int(e.get("level", 1)),
		]
		detail_kind.add_theme_color_override("font_color", Color(rm[1]))
		var req: int = int(e.get("req_level", 1))
		var lv_ok: bool = player_lv >= req
		detail_req.text = "Yêu cầu: Cấp %d %s" % [req, "✓" if lv_ok else "✗ (Chưa đủ cấp)"]
		detail_req.add_theme_color_override("font_color", UP if lv_ok else DOWN)
		detail_req.visible = true
	else:
		detail_kind.text = String(e.get("category_name", "Vật phẩm tiêu hao"))
		detail_kind.add_theme_color_override("font_color", Color("#24523a"))
		detail_req.visible = false

	_fill_lines(stats_box, e.get("lines", []).map(func(t): return ["◆ " + str(t), null]))
	var lore_text := String(e.get("lore", ""))
	lore_label.text = lore_text
	lore_label.visible = lore_text != ""

	if is_eq:
		compare_col.visible = true
		var cmp_name := String(e.get("compare_name", ""))
		compare_head.text = ("So với đang mặc: %s" % cmp_name) if cmp_name != "" else "Ô trang bị hiện đang trống"
		var cmp_lines: Array = e.get("compare_lines", [])
		if cmp_lines.is_empty():
			_fill_lines(compare_box, [["Không thay đổi chỉ số", null]])
		else:
			_fill_lines(compare_box, cmp_lines)
	else:
		compare_col.visible = false
		_fill_lines(compare_box, [])

	var remaining: int = int(e.get("remaining_stock", -1))
	var max_stock: int = int(e.get("max_stock", -1))
	if remaining >= 0:
		if remaining == 0:
			_stock_label.text = "Hết hàng"
			_stock_label.add_theme_color_override("font_color", DOWN)
		elif max_stock > 1:
			_stock_label.text = "Còn %d / %d" % [remaining, max_stock]
			_stock_label.add_theme_color_override("font_color", INK_MUTED)
		else:
			_stock_label.text = "Còn %d" % remaining
			_stock_label.add_theme_color_override("font_color", INK_MUTED)
		_stock_label.visible = true
	else:
		_stock_label.visible = false

	_refresh_qty_and_footer(e)


func _refresh_qty_and_footer(e: Dictionary) -> void:
	var is_eq: bool = bool(e.get("is_equipment", false))
	var price: int = int(e.get("price", 0))
	var max_stock: int = int(e.get("max_stock", -1))
	var sold_out: bool = bool(e.get("sold_out", false))
	var owned: bool = bool(e.get("owned", false))
	var level_ok: bool = bool(e.get("level_ok", true))
	var can_afford: bool = bool(e.get("can_afford", false))

	var show_qty := (not is_eq) and (max_stock != 1) and (not sold_out)
	var max_q := _max_buy_qty(e)
	if not show_qty or max_q <= 0:
		_buy_qty = 1
	else:
		_buy_qty = clampi(_buy_qty, 1, max_q)

	_qty_box.visible = show_qty
	if show_qty:
		_qty_value_label.text = "×%d" % _buy_qty
		_qty_minus_btn.disabled = (not can_afford) or (_buy_qty <= 1)
		_qty_plus_btn.disabled = (not can_afford) or (_buy_qty >= max_q)
		_qty_max_btn.disabled = (not can_afford) or (_buy_qty >= max_q)

	var total_price := price * _buy_qty
	action_price.text = "%s vàng" % TWFUI.fmt_int(total_price)
	var can_buy := not sold_out and level_ok and can_afford and max_q >= 1

	if sold_out:
		action_warn.text = "Bạn đã sở hữu trang bị này." if (owned and is_eq) else "Mặt hàng này đã hết."
		action_warn.add_theme_color_override("font_color", UP if (owned and is_eq) else INK_MUTED)
		action_warn.visible = true
	elif not level_ok:
		action_warn.text = "Cần đạt cấp %d để mua món này." % int(e.get("req_level", 1))
		action_warn.add_theme_color_override("font_color", DOWN)
		action_warn.visible = true
	elif not can_afford:
		action_warn.text = "Không đủ vàng để mua."
		action_warn.add_theme_color_override("font_color", DOWN)
		action_warn.visible = true
	else:
		action_warn.visible = false

	buy_btn.disabled = not can_buy
	buy_equip_btn.visible = is_eq
	buy_equip_btn.disabled = not can_buy


func _fill_lines(box: VBoxContainer, rows: Array) -> void:
	for c in box.get_children():
		box.remove_child(c)
		c.queue_free()
	for row in rows:
		var lb := Label.new()
		lb.theme_type_variation = &"InkBodyBold"
		lb.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		var dir_flag: Variant = row[1]
		lb.text = (("▲ " if dir_flag else "▼ ") if dir_flag != null else "") + str(row[0])
		lb.add_theme_color_override("font_color", INK if dir_flag == null else (UP if dir_flag else DOWN))
		box.add_child(lb)


func _open_confirm(equip_now: bool) -> void:
	var e := _find_selected()
	if e.is_empty():
		return
	var max_q := _max_buy_qty(e)
	if bool(e.get("sold_out", false)) or not bool(e.get("level_ok", true)) or not bool(e.get("can_afford", false)) or max_q < 1:
		return
	var qty := 1 if equip_now else clampi(_buy_qty, 1, max_q)
	_pending_buy_id = String(e.get("id", ""))
	_pending_equip_now = equip_now
	_pending_buy_qty = qty
	var total_price := int(e.get("price", 0)) * qty
	var msg := ""
	if qty > 1:
		msg = "Bạn có chắc muốn mua \"%s\" ×%d với giá %s vàng?" % [
			String(e.get("name", "")),
			qty,
			TWFUI.fmt_int(total_price),
		]
	else:
		msg = "Bạn có chắc muốn mua \"%s\" với giá %s vàng?" % [
			String(e.get("name", "")),
			TWFUI.fmt_int(total_price),
		]
	if equip_now:
		msg += "\nTrang bị sẽ được mặc ngay sau khi mua."
	confirm_body.text = msg
	confirm_overlay.visible = true


func _close_confirm() -> void:
	confirm_overlay.visible = false
	_pending_buy_id = ""
	_pending_equip_now = false
	_pending_buy_qty = 1


func _confirm_purchase() -> void:
	var id := _pending_buy_id
	var equip_now := _pending_equip_now
	var qty := _pending_buy_qty
	_close_confirm()
	_buy_qty = 1
	if id != "":
		buy_requested.emit(id, equip_now, qty)


func _request_close() -> void:
	_close_confirm()
	closed.emit()


func _unhandled_input(e: InputEvent) -> void:
	if not is_visible_in_tree():
		return
	if e.is_action_pressed("ui_cancel"):
		if confirm_overlay.visible:
			_close_confirm()
		else:
			_request_close()
		get_viewport().set_input_as_handled()
		return
	# Chặn các phím tắt mở Sổ / Bản đồ khi đang mở shop
	for a in [&"open_book", &"open_map"]:
		if e.is_action_pressed(a):
			get_viewport().set_input_as_handled()
