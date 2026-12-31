## Giao diện tiệm: tủ gỗ giữa màn hình, mỗi món đứng trên một bệ ở hai kệ, chi tiết nằm trên mặt quầy.
## Không gọi trực tiếp autoload gameplay — nhận dữ liệu qua set_data(d) và phát signal lên ShopBinder.
## d = {
##   shop_name: String,
##   gold: int,
##   player_level: int,
##   entries: [ { id, name, category, category_name, is_equipment, slot, slot_name, rarity,
##                level, req_level, upgrade, icon, price, max_stock, remaining_stock, sold_out, owned,
##                equipped, level_ok, can_afford, lines, lore, compare_name, compare_lines } ]
## }
## Bàn phím: mũi tên di chuyển, Enter mua, Esc đóng (dùng các action ui_* có sẵn).
extends Control
class_name TWFShopUI

signal buy_requested(item_id: String, equip_now: bool, quantity: int)
signal closed

const RARITY_META := {
	"common": ["Thường", "#4a4540"],
	"rare": ["Hiếm", "#24466c"],
	"epic": ["Sử thi", "#4a2e75"],
	"legendary": ["Huyền thoại", "#6e450a"],
}
## Thứ tự bày hàng: độ hiếm cao đứng trước, vật phẩm tiêu hao đứng sau trang bị.
const RARITY_ORDER := ["legendary", "epic", "rare", "common"]
const INK_MUTED := Color("#5b4c3d")
const GOLD_COL := Color("#6d4208")
const CONSUMABLE_COL := Color("#24523a")
const UP := Color("#24491b")
const DOWN := Color("#8b1e16")
const PRICE_LACKING := Color("#c01f16")
const NOTICE_TIME := 2.6
const FADE_TIME := 0.22
const MAX_QTY := 99
const ARROWS := {
	&"ui_left": Vector2i.LEFT, &"ui_right": Vector2i.RIGHT,
	&"ui_up": Vector2i.UP, &"ui_down": Vector2i.DOWN,
}

@export var icon_yes: Texture2D
@export var icon_no: Texture2D
@export var icon_up: Texture2D
@export var icon_down: Texture2D

@onready var panel: Control = $Cabinet
@onready var title_label: Label = $Cabinet/Board/Title
@onready var gold_label: Label = $Cabinet/GoldPill/Row/Amount
@onready var filter_bar: HBoxContainer = $Cabinet/Filters/Row
@onready var filter_tip: Control = $Cabinet/FilterTip
@onready var filter_tip_label: Label = $Cabinet/FilterTip/Bubble/Label
@onready var pager: Control = $Cabinet/Tools/Pager
@onready var prev_btn: Button = $Cabinet/Tools/Pager/PrevBtn
@onready var next_btn: Button = $Cabinet/Tools/Pager/NextBtn
@onready var page_label: Label = $Cabinet/Tools/Pager/PageLabel
@onready var close_btn: Button = $Cabinet/Tools/CloseBtn
@onready var shelves: Array[Control] = [$Cabinet/Shelf1, $Cabinet/Shelf2]
@onready var empty_label: Label = $Cabinet/EmptyLabel

@onready var detail_name: Label = $Cabinet/Detail/Info/Name
@onready var detail_kind: Label = $Cabinet/Detail/Info/Kind
@onready var detail_req_row: Control = $Cabinet/Detail/Info/ReqRow
@onready var detail_req: Label = $Cabinet/Detail/Info/ReqRow/Req
@onready var detail_req_mark: TextureRect = $Cabinet/Detail/Info/ReqRow/Mark
@onready var lore_label: Label = $Cabinet/Detail/Info/Lore
@onready var stats_scroll: ScrollContainer = $Cabinet/Detail/Stats
@onready var stats_head: Label = $Cabinet/Detail/Stats/Row/StatsCol/Head
@onready var stats_lines: Label = $Cabinet/Detail/Stats/Row/StatsCol/Lines
@onready var compare_col: Control = $Cabinet/Detail/Stats/Row/CompareCol
@onready var compare_head: Label = $Cabinet/Detail/Stats/Row/CompareCol/Head
@onready var compare_lines: RichTextLabel = $Cabinet/Detail/Stats/Row/CompareCol/Lines

@onready var buy_box: Control = $Cabinet/Detail/Buy
@onready var action_price: Label = $Cabinet/Detail/Buy/PriceRow/Price
@onready var qty_box: Control = $Cabinet/Detail/Buy/PriceRow/Qty
@onready var qty_minus_btn: Button = $Cabinet/Detail/Buy/PriceRow/Qty/MinusBtn
@onready var qty_value_label: Label = $Cabinet/Detail/Buy/PriceRow/Qty/Value
@onready var qty_plus_btn: Button = $Cabinet/Detail/Buy/PriceRow/Qty/PlusBtn
@onready var qty_max_btn: Button = $Cabinet/Detail/Buy/PriceRow/Qty/MaxBtn
@onready var status_label: Label = $Cabinet/Detail/Buy/Status
@onready var buy_btn: Button = $Cabinet/Detail/Buy/Buttons/BuyBtn
@onready var buy_equip_btn: Button = $Cabinet/Detail/Buy/Buttons/BuyEquipBtn

@onready var confirm_overlay: Control = $ConfirmOverlay
@onready var confirm_body: Label = $ConfirmOverlay/Dialog/VBox/Body
@onready var confirm_cancel: Button = $ConfirmOverlay/Dialog/VBox/Buttons/CancelBtn
@onready var confirm_ok: Button = $ConfirmOverlay/Dialog/VBox/Buttons/ConfirmBtn

var _data: Dictionary = {}
var _filter_key := "all"
var _page := 0
var _selected_id := ""
var _buy_qty := 1
var _pending_buy_id := ""
var _pending_equip_now := false
var _pending_buy_qty := 1
var _notice := ""
var _notice_id := 0
var _fade_tween: Tween
## Lần bấm gần nhất là phím hay chuột: dùng chuột thì không vẽ viền chọn.
var _by_keyboard := false
## Các thẻ dựng sẵn trong scene: _cards[kệ][ô].
var _cards: Array[Array] = []


## Dòng gợi ý phím ở chân bảng: cảm ứng không dùng tới.
func _refresh_key_hint() -> void:
	($Cabinet/Hint as CanvasItem).visible = not TWFTouch.is_active()


func _ready() -> void:
	add_to_group(&"esc_menu_blocker")    # đang mở shop thì Esc không bật menu Cài đặt
	visible = false
	confirm_overlay.visible = false
	_refresh_key_hint()
	TWFSettings.add_keybind_listener(_refresh_key_hint)
	for shelf in shelves:
		var row: Array = []
		for c in shelf.get_node("Row").get_children():
			var card := c as TWFShopItemCard
			card.item_selected.connect(_on_card_selected)
			row.append(card)
		_cards.append(row)

	close_btn.pressed.connect(_request_close)
	prev_btn.pressed.connect(_turn_page.bind(-1))
	next_btn.pressed.connect(_turn_page.bind(1))
	buy_btn.pressed.connect(_open_confirm.bind(false))
	buy_equip_btn.pressed.connect(_open_confirm.bind(true))
	qty_minus_btn.pressed.connect(_change_qty.bind(-1))
	qty_plus_btn.pressed.connect(_change_qty.bind(1))
	qty_max_btn.pressed.connect(_change_qty.bind(MAX_QTY))
	confirm_cancel.pressed.connect(_cancel_confirm)
	confirm_ok.pressed.connect(_confirm_purchase)
	for btn: Button in filter_bar.get_children():
		btn.pressed.connect(_on_filter_pressed.bind(String(btn.get_meta("filter", "all"))))
		for s: Signal in [btn.mouse_entered, btn.mouse_exited, btn.focus_entered, btn.focus_exited]:
			s.connect(_refresh_filter_tip, CONNECT_DEFERRED)


# ---------------------------------------------------------------- Mở / đóng / nhận dữ liệu
func open_panel() -> void:
	_page = 0
	_selected_id = ""
	_buy_qty = 1
	_notice = ""
	_by_keyboard = false
	_close_confirm()
	_set_filter("all")
	visible = true
	if _fade_tween and _fade_tween.is_valid():
		_fade_tween.kill()
	modulate.a = 0.0
	_fade_tween = create_tween()
	_fade_tween.tween_property(self, "modulate:a", 1.0, FADE_TIME).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


func close_panel() -> void:
	_close_confirm()
	if _fade_tween and _fade_tween.is_valid():
		_fade_tween.kill()
	visible = false
	modulate.a = 1.0


func set_data(d: Dictionary) -> void:
	_data = d
	title_label.text = String(d.get("shop_name", "Cửa Hàng Trang Bị"))
	gold_label.text = TWFUI.fmt_int(int(d.get("gold", 0)))
	_rebuild_shelves()
	if is_visible_in_tree() and not confirm_overlay.visible:
		_focus_selected()


## Báo một dòng ngay trên nút mua, tự trở lại dòng trạng thái thường sau vài giây.
func show_notice(text: String) -> void:
	_notice = text
	_notice_id += 1
	var id := _notice_id
	_refresh_buy_box(_find_selected())
	await get_tree().create_timer(NOTICE_TIME).timeout
	if id == _notice_id:
		_clear_notice()


func _clear_notice() -> void:
	if _notice != "":
		_notice = ""
		_refresh_buy_box(_find_selected())


# ---------------------------------------------------------------- Bày hàng
func _on_filter_pressed(key: String) -> void:
	_set_filter(key)
	_page = 0
	_rebuild_shelves()


func _set_filter(key: String) -> void:
	_filter_key = key
	for btn: Button in filter_bar.get_children():
		btn.set_pressed_no_signal(String(btn.get_meta("filter", "all")) == key)


func _matches_filter(e: Dictionary) -> bool:
	var is_eq := bool(e.get("is_equipment", false))
	match _filter_key:
		"all":
			return true
		"consumable":
			return not is_eq
	return is_eq and String(e.get("slot", "")) == _filter_key


static func _shelf_rank(e: Dictionary) -> int:
	if not bool(e.get("is_equipment", false)):
		return RARITY_ORDER.size()
	var i := RARITY_ORDER.find(String(e.get("rarity", "common")))
	return i if i >= 0 else RARITY_ORDER.size() - 1


## Các món của mục đang lọc, món hiếm trước; cùng độ hiếm thì giữ thứ tự của tiệm.
func _sorted_entries() -> Array:
	var out: Array = []
	for rank in RARITY_ORDER.size() + 1:
		for e: Dictionary in _data.get("entries", []):
			if _shelf_rank(e) == rank and _matches_filter(e):
				out.append(e)
	return out


func _rebuild_shelves() -> void:
	var items := _sorted_entries()
	var per_shelf: int = _cards[0].size()
	var per_page := per_shelf * _cards.size()
	var pages := maxi(1, ceili(float(items.size()) / per_page))
	_page = clampi(_page, 0, pages - 1)
	var shown := items.slice(_page * per_page, (_page + 1) * per_page)
	_keep_or_move_selection(shown)

	for s in _cards.size():
		var row_items := shown.slice(s * per_shelf, (s + 1) * per_shelf)
		for i in per_shelf:
			var card: TWFShopItemCard = _cards[s][i]
			card.visible = i < row_items.size()
			if card.visible:
				card.setup(row_items[i], String(row_items[i].get("id", "")) == _selected_id)
		_place_props(shelves[s], row_items.size())

	pager.visible = pages > 1
	page_label.text = "%d/%d" % [_page + 1, pages]
	_set_enabled(prev_btn, _page > 0)
	_set_enabled(next_btn, _page < pages - 1)
	empty_label.visible = items.is_empty()
	empty_label.text = "Cửa hàng hiện chưa có mặt hàng nào được bày bán." \
		if (_data.get("entries", []) as Array).is_empty() else "Không có mặt hàng nào thuộc mục này."
	_refresh_detail()


## Giữ món đang chọn nếu còn hàng; nếu không thì sang món kế bên còn hàng, hết thì lùi lại món phía trước.
func _keep_or_move_selection(shown: Array) -> void:
	var at := shown.find_custom(func(e: Dictionary) -> bool: return String(e.get("id", "")) == _selected_id)
	if at >= 0 and not bool(shown[at].get("sold_out", false)):
		return
	var before := shown.slice(0, maxi(at, 0))
	before.reverse()
	_selected_id = ""
	_buy_qty = 1
	for e: Dictionary in shown.slice(at + 1) + before:
		if not bool(e.get("sold_out", false)):
			_selected_id = String(e.get("id", ""))
			return


## Đồ trang trí đứng xen giữa các bệ: số món lẻ và chẵn có khoảng trống lệch nhau nửa ô.
func _place_props(shelf: Control, item_count: int) -> void:
	var props := shelf.get_node("Props") as Control
	var is_odd := item_count % 2 == 1
	props.position.x = shelf.size.x / _cards[0].size() * 0.5 if is_odd else 0.0
	(props.get_child(-1) as Control).visible = not is_odd


func _turn_page(step: int) -> void:
	_page += step
	_selected_id = ""
	_rebuild_shelves()
	_focus_selected()


func _on_card_selected(item_id: String) -> void:
	if _selected_id == item_id:
		return
	_selected_id = item_id
	_buy_qty = 1
	_notice = ""
	for card in _visible_cards():
		card.set_selected(String(card.entry_data.get("id", "")) == item_id)
	_refresh_detail()


func _visible_cards() -> Array[TWFShopItemCard]:
	var out: Array[TWFShopItemCard] = []
	for row in _cards:
		for card: TWFShopItemCard in row:
			if card.visible:
				out.append(card)
	return out


func _find_selected() -> Dictionary:
	for e: Dictionary in _data.get("entries", []):
		if String(e.get("id", "")) == _selected_id:
			return e
	return {}


## Tên mục lọc hiện dưới icon đang rê chuột, hoặc icon đang được phím mũi tên chọn tới.
func _refresh_filter_tip() -> void:
	var target: Button = null
	for btn: Button in filter_bar.get_children():
		if btn.is_hovered():
			target = btn
			break
		if btn.has_focus(true):
			target = btn
	filter_tip.visible = target != null
	if target == null:
		return
	filter_tip_label.text = String(target.get_meta("label", ""))
	filter_tip.reset_size()
	var center := target.get_global_rect().get_center()
	filter_tip.position.x = roundf((panel.get_global_transform().affine_inverse() * center).x - filter_tip.size.x * 0.5)


# ---------------------------------------------------------------- Chi tiết trên mặt quầy
func _refresh_detail() -> void:
	var e := _find_selected()
	var has_item := not e.is_empty()
	var is_eq := bool(e.get("is_equipment", false))
	detail_name.visible = has_item
	detail_kind.visible = has_item
	detail_req_row.visible = is_eq
	stats_scroll.visible = has_item
	stats_scroll.scroll_vertical = 0
	_refresh_buy_box(e)
	if not has_item:
		lore_label.visible = not empty_label.visible
		lore_label.text = "Các món ở mục này đã hết hàng."
		return

	detail_name.text = String(e.get("name", ""))
	var lore := String(e.get("lore", ""))
	lore_label.visible = lore != ""
	lore_label.text = lore
	stats_lines.text = "\n".join(PackedStringArray(e.get("lines", [])))
	compare_col.visible = is_eq
	if not is_eq:
		detail_kind.text = String(e.get("category_name", "Vật phẩm tiêu hao"))
		detail_kind.add_theme_color_override("font_color", CONSUMABLE_COL)
		stats_head.text = "Công dụng"
		return

	var meta: Array = RARITY_META.get(String(e.get("rarity", "common")), RARITY_META["common"])
	detail_kind.text = "%s · %s · Cấp vật phẩm %d" % [meta[0], String(e.get("slot_name", "")), int(e.get("level", 1))]
	detail_kind.add_theme_color_override("font_color", Color(meta[1]))
	var level_ok := bool(e.get("level_ok", true))
	detail_req.text = "Yêu cầu cấp %d" % int(e.get("req_level", 1))
	detail_req.add_theme_color_override("font_color", UP if level_ok else DOWN)
	detail_req_mark.texture = icon_yes if level_ok else icon_no
	detail_req_mark.modulate = UP if level_ok else DOWN
	stats_head.text = "Chỉ số"
	var worn := String(e.get("compare_name", ""))
	compare_head.text = "Đang mặc: %s" % worn if worn != "" else "Bạn chưa mặc món nào"
	_fill_compare(e.get("compare_lines", []))


func _fill_compare(rows: Array) -> void:
	compare_lines.clear()
	if rows.is_empty():
		compare_lines.add_text("Không thay đổi chỉ số")
	for i in rows.size():
		var better: bool = rows[i][1]
		var col := UP if better else DOWN
		if i > 0:
			compare_lines.newline()
		compare_lines.add_image(icon_up if better else icon_down, 14, 14, col)
		compare_lines.push_color(col)
		compare_lines.add_text(" " + String(rows[i][0]))
		compare_lines.pop()


func _max_buy_qty(e: Dictionary) -> int:
	if e.is_empty() or bool(e.get("sold_out", false)):
		return 0
	var price := int(e.get("price", 0))
	var limit := floori(float(_data.get("gold", 0)) / price) if price > 0 else MAX_QTY
	var remaining := int(e.get("remaining_stock", -1))
	return clampi(limit, 0, remaining if remaining >= 0 else MAX_QTY)


func _change_qty(delta: int) -> void:
	_buy_qty += delta
	_notice = ""
	_refresh_buy_box(_find_selected())
	if get_viewport().gui_get_focus_owner() == null:    # nút vừa bấm đã chạm giới hạn nên bị khóa
		(buy_btn if delta > 0 else qty_plus_btn).grab_focus(not _by_keyboard)


func _refresh_buy_box(e: Dictionary) -> void:
	buy_box.visible = not e.is_empty()
	if e.is_empty():
		_buy_qty = 1
		return
	var is_eq := bool(e.get("is_equipment", false))
	var sold_out := bool(e.get("sold_out", false))
	var can_afford := bool(e.get("can_afford", false))
	var max_q := _max_buy_qty(e)
	var can_buy := _can_buy(e)
	_buy_qty = clampi(_buy_qty, 1, maxi(1, max_q))

	qty_box.visible = not is_eq and int(e.get("max_stock", -1)) != 1 and not sold_out
	qty_value_label.text = "×%d" % _buy_qty
	_set_enabled(qty_minus_btn, can_buy and _buy_qty > 1)
	_set_enabled(qty_plus_btn, can_buy and _buy_qty < max_q)
	_set_enabled(qty_max_btn, can_buy and _buy_qty < max_q)
	action_price.text = "%s vàng" % TWFUI.fmt_int(int(e.get("price", 0)) * _buy_qty)
	action_price.add_theme_color_override("font_color", GOLD_COL if can_afford else PRICE_LACKING)
	_set_enabled(buy_btn, can_buy)
	buy_equip_btn.visible = is_eq
	_set_enabled(buy_equip_btn, can_buy)

	var status := _status_of(e)
	status_label.text = status[0]
	status_label.add_theme_color_override("font_color", status[1])


func _can_buy(e: Dictionary) -> bool:
	return bool(e.get("level_ok", true)) and bool(e.get("can_afford", false)) and _max_buy_qty(e) >= 1


## Dòng trạng thái trên nút mua: [chữ, màu].
func _status_of(e: Dictionary) -> Array:
	var remaining := int(e.get("remaining_stock", -1))
	var max_stock := int(e.get("max_stock", -1))
	if _notice != "":
		return [_notice, UP]
	if bool(e.get("sold_out", false)):
		return ["Mặt hàng này đã hết.", DOWN]
	if not bool(e.get("level_ok", true)):
		return ["Cần đạt cấp %d để mua món này." % int(e.get("req_level", 1)), DOWN]
	if not bool(e.get("can_afford", false)):
		return ["Không đủ vàng để mua.", DOWN]
	if remaining < 0:
		return ["", INK_MUTED]
	return ["Tiệm còn %d/%d" % [remaining, max_stock] if max_stock > 1 else "Tiệm còn %d" % remaining, INK_MUTED]


# ---------------------------------------------------------------- Xác nhận mua
func _open_confirm(equip_now: bool) -> void:
	var e := _find_selected()
	if e.is_empty() or not _can_buy(e):
		return
	_pending_buy_id = String(e.get("id", ""))
	_pending_equip_now = equip_now
	_pending_buy_qty = 1 if equip_now else _buy_qty
	confirm_body.text = "Mua \"%s\"%s với giá %s vàng?" % [
		String(e.get("name", "")),
		" ×%d" % _pending_buy_qty if _pending_buy_qty > 1 else "",
		TWFUI.fmt_int(int(e.get("price", 0)) * _pending_buy_qty),
	]
	if equip_now:
		confirm_body.text += "\nTrang bị sẽ được mặc ngay sau khi mua."
	confirm_overlay.visible = true
	confirm_ok.grab_focus(not _by_keyboard)


func _close_confirm() -> void:
	confirm_overlay.visible = false
	_pending_buy_id = ""
	_pending_equip_now = false
	_pending_buy_qty = 1


func _cancel_confirm() -> void:
	_close_confirm()
	_focus_selected()


func _confirm_purchase() -> void:
	var id := _pending_buy_id
	var equip_now := _pending_equip_now
	var qty := _pending_buy_qty
	_close_confirm()
	_buy_qty = 1
	if id != "":
		buy_requested.emit(id, equip_now, qty)
	_focus_selected()


func _request_close() -> void:
	_close_confirm()
	closed.emit()


# ---------------------------------------------------------------- Bàn phím
func _input(e: InputEvent) -> void:
	if not is_visible_in_tree():
		return
	if e.is_pressed():
		_by_keyboard = not e is InputEventMouse
	for action: StringName in ARROWS:
		if e.is_action_pressed(action, true):
			_move_focus(ARROWS[action])
			get_viewport().set_input_as_handled()
			return
	var card := get_viewport().gui_get_focus_owner() as TWFShopItemCard
	if card and e.is_action_pressed(&"ui_accept") and not confirm_overlay.visible:
		_on_card_selected(String(card.entry_data.get("id", "")))    # Enter mua đúng món đang đứng
		_open_confirm(false)
		get_viewport().set_input_as_handled()


func _unhandled_input(e: InputEvent) -> void:
	if not is_visible_in_tree():
		return
	if e.is_action_pressed("ui_cancel"):
		if confirm_overlay.visible:
			_cancel_confirm()
		else:
			_request_close()
		get_viewport().set_input_as_handled()
		return
	# Chặn các phím tắt mở Sổ / Bản đồ khi đang mở shop
	for a in [&"open_book", &"open_map"]:
		if e.is_action_pressed(a):
			get_viewport().set_input_as_handled()


## Đi theo từng hàng: bộ lọc và nút trên cùng → hai kệ → các nút ở quầy. Nút đang khóa được bỏ qua.
func _move_focus(dir: Vector2i) -> void:
	var owner_ctl := get_viewport().gui_get_focus_owner()
	if confirm_overlay.visible:
		(confirm_cancel if owner_ctl == confirm_ok else confirm_ok).grab_focus()
		return
	var rows := _focus_rows()
	var y := rows.find_custom(func(r: Array) -> bool: return r.has(owner_ctl))
	if y < 0:
		_focus_selected()
		return
	var row: Array = rows[y]
	var x := row.find(owner_ctl)
	if dir.x != 0:
		if x + dir.x >= 0 and x + dir.x < row.size():
			(row[x + dir.x] as Control).grab_focus()
		elif owner_ctl is TWFShopItemCard and pager.visible and not (next_btn if dir.x > 0 else prev_btn).disabled:
			_turn_page(dir.x)
		return
	if y + dir.y < 0 or y + dir.y >= rows.size():
		return
	var next_row: Array = rows[y + dir.y]
	if next_row.has(close_btn):
		(filter_bar.get_children().filter(func(b: Button) -> bool: return b.button_pressed)[0] as Button).grab_focus()
	elif next_row.has(buy_btn):
		buy_btn.grab_focus()
	elif buy_box.is_ancestor_of(owner_ctl):
		_focus_selected()
	else:
		_nearest_in(next_row, owner_ctl).grab_focus()


func _focus_rows() -> Array[Array]:
	var rows: Array[Array] = [filter_bar.get_children() + [prev_btn, next_btn, close_btn]]
	rows.append_array(_cards)
	rows.append([qty_minus_btn, qty_plus_btn, qty_max_btn, buy_btn, buy_equip_btn])
	var out: Array[Array] = []
	for r in rows:
		var usable := r.filter(func(b: Button) -> bool: return b.is_visible_in_tree() and b.focus_mode != FOCUS_NONE)
		if not usable.is_empty():
			out.append(usable)
	return out


static func _nearest_in(row: Array, from: Control) -> Control:
	var x := from.get_global_rect().get_center().x
	var best: Control = row[0]
	for c: Control in row:
		if absf(c.get_global_rect().get_center().x - x) < absf(best.get_global_rect().get_center().x - x):
			best = c
	return best


## Đưa điểm chọn của bàn phím về món đang chọn.
func _focus_selected() -> void:
	for card in _visible_cards():
		if String(card.entry_data.get("id", "")) == _selected_id:
			card.grab_focus(not _by_keyboard)
			return
	close_btn.grab_focus(not _by_keyboard)


## Nút khóa không nhận phím; nếu đang đứng ở nút vừa bị khóa thì phím tiếp theo quay về món đang chọn.
func _set_enabled(btn: Button, on: bool) -> void:
	btn.disabled = not on
	btn.focus_mode = FOCUS_ALL if on else FOCUS_NONE
