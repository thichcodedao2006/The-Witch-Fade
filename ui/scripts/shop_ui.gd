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

signal buy_requested(item_id: String, equip_now: bool)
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
@onready var detail_name: Label = $Drawer/Margin/RootVBox/DetailPanel/Margin/Content/TopRow/TitleCol/Name
@onready var detail_kind: Label = $Drawer/Margin/RootVBox/DetailPanel/Margin/Content/TopRow/TitleCol/Kind
@onready var detail_req: Label = $Drawer/Margin/RootVBox/DetailPanel/Margin/Content/TopRow/TitleCol/Req
@onready var stats_box: VBoxContainer = $Drawer/Margin/RootVBox/DetailPanel/Margin/Content/MidRow/StatsCol/StatsList
@onready var lore_label: Label = $Drawer/Margin/RootVBox/DetailPanel/Margin/Content/MidRow/StatsCol/Lore
@onready var compare_col: VBoxContainer = $Drawer/Margin/RootVBox/DetailPanel/Margin/Content/MidRow/CompareCol
@onready var compare_head: Label = $Drawer/Margin/RootVBox/DetailPanel/Margin/Content/MidRow/CompareCol/CompareHead
@onready var compare_box: VBoxContainer = $Drawer/Margin/RootVBox/DetailPanel/Margin/Content/MidRow/CompareCol/CompareList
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
var _pending_buy_id := ""
var _pending_equip_now := false
var _slide_tween: Tween


func _ready() -> void:
	add_to_group(&"esc_menu_blocker")    # đang mở shop thì Esc không bật menu Cài đặt
	visible = false
	confirm_overlay.visible = false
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


func open_panel() -> void:
	_filter_key = "all"
	_selected_id = ""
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

	for e in items:
		var card := CARD_SCENE.instantiate() as TWFShopItemCard
		grid.add_child(card)
		var id := String(e.get("id", ""))
		card.setup(e, id == _selected_id)
		card.item_selected.connect(_on_card_selected)


func _on_card_selected(item_id: String) -> void:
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

	var price: int = int(e.get("price", 0))
	action_price.text = "%s vàng" % TWFUI.fmt_int(price)

	var sold_out: bool = bool(e.get("sold_out", false))
	var owned: bool = bool(e.get("owned", false))
	var level_ok: bool = bool(e.get("level_ok", true))
	var can_afford: bool = bool(e.get("can_afford", false))
	var can_buy := not sold_out and level_ok and can_afford

	if sold_out:
		action_warn.text = "Bạn đã sở hữu trang bị này." if owned else "Mặt hàng này đã hết."
		action_warn.add_theme_color_override("font_color", UP if owned else INK_MUTED)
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
	if bool(e.get("sold_out", false)) or not bool(e.get("level_ok", true)) or not bool(e.get("can_afford", false)):
		return
	_pending_buy_id = String(e.get("id", ""))
	_pending_equip_now = equip_now
	var msg := "Bạn có chắc muốn mua \"%s\" với giá %s vàng?" % [
		String(e.get("name", "")),
		TWFUI.fmt_int(int(e.get("price", 0))),
	]
	if equip_now:
		msg += "\nTrang bị sẽ được mặc ngay sau khi mua."
	confirm_body.text = msg
	confirm_overlay.visible = true


func _close_confirm() -> void:
	confirm_overlay.visible = false
	_pending_buy_id = ""
	_pending_equip_now = false


func _confirm_purchase() -> void:
	var id := _pending_buy_id
	var equip_now := _pending_equip_now
	_close_confirm()
	if id != "":
		buy_requested.emit(id, equip_now)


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
	for a in [&"open_inventory", &"open_skills", &"open_journal", &"open_map"]:
		if e.is_action_pressed(a):
			get_viewport().set_input_as_handled()
