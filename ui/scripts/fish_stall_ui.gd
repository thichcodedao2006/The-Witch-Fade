## Giao diện sạp thu mua cá: bốn khay là cá trong túi người chơi, cái cân cho xem số tiền, bán ở mặt quầy.
## Không gọi trực tiếp autoload gameplay — nhận dữ liệu qua set_data(d) và phát signal lên FishStallBinder.
## d = {
##   stall_name: String, gold: int, slots_left: int, slots_max: int, refill_text: String,
##   entries (cá đắt trước): [ { id, name, icon, rarity, rarity_name, lore, price, low_price,
##                               have, held, free, quest, known } ]
## }
## have: trong túi · held: giữ cho nhiệm vụ · free: bán được · known: đã từng câu được.
## Bàn phím: mũi tên di chuyển, Enter bán, Esc đóng (dùng các action ui_* có sẵn).
extends Control
class_name TWFFishStallUI

## { id cá: số con }
signal sell_requested(orders: Dictionary)
signal closed

const INK_MUTED := Color("#5b4c3d")
const UP := Color("#24491b")
const DOWN := Color("#8b1e16")
const GAUGE_COLOR := Color("#f3e6c6")
const GAUGE_FULL := Color("#ffb37a")
const NOTICE_TIME := 3.2
const FADE_TIME := 0.22
const ARROWS := {
	&"ui_left": Vector2i.LEFT, &"ui_right": Vector2i.RIGHT,
	&"ui_up": Vector2i.UP, &"ui_down": Vector2i.DOWN,
}

@export var pip_free: StyleBox
@export var pip_used: StyleBox
@export var pip_pending: StyleBox

@onready var trays: Array[Node] = $Cabinet/Trays.get_children()
@onready var scale_view: TWFFishScale = $Cabinet/Scale
@onready var title_label: Label = $Cabinet/Board/Title
@onready var gold_label: Label = $Cabinet/GoldPill/Row/Amount
@onready var gauge: Control = $Cabinet/GaugeBox/Gauge
@onready var pips: Array[Node] = $Cabinet/GaugeBox/Gauge/Row/Pips.get_children()
@onready var gauge_label: Label = $Cabinet/GaugeBox/Gauge/Row/Label
@onready var gauge_tip: Control = $Cabinet/GaugeTipBox
@onready var gauge_tip_label: Label = $Cabinet/GaugeTipBox/Tip/Label
@onready var close_btn: Button = $Cabinet/CloseBtn

@onready var detail_name: Label = $Cabinet/Detail/Info/Name
@onready var detail_kind: Label = $Cabinet/Detail/Info/Kind
@onready var lore_label: Label = $Cabinet/Detail/Info/Lore
@onready var stats_box: Control = $Cabinet/Detail/Stats
@onready var stats_rows: Control = $Cabinet/Detail/Stats/Rows
@onready var quest_line: Label = $Cabinet/Detail/Stats/Quest
@onready var price_row: Control = $Cabinet/Detail/Sell/PriceRow
@onready var total_label: Label = $Cabinet/Detail/Sell/PriceRow/Total
@onready var qty_box: Control = $Cabinet/Detail/Sell/PriceRow/Qty
@onready var qty_minus_btn: Button = $Cabinet/Detail/Sell/PriceRow/Qty/MinusBtn
@onready var qty_value_label: Label = $Cabinet/Detail/Sell/PriceRow/Qty/Value
@onready var qty_plus_btn: Button = $Cabinet/Detail/Sell/PriceRow/Qty/PlusBtn
@onready var qty_max_btn: Button = $Cabinet/Detail/Sell/PriceRow/Qty/MaxBtn
@onready var status_label: Label = $Cabinet/Detail/Sell/Status
@onready var sell_btn: Button = $Cabinet/Detail/Sell/Buttons/SellBtn
@onready var sell_all_btn: Button = $Cabinet/Detail/Sell/Buttons/SellAllBtn

@onready var confirm_overlay: Control = $ConfirmOverlay
@onready var confirm_rows: Array[Node] = $ConfirmOverlay/Center/Dialog/VBox/Rows.get_children()
@onready var confirm_total: Label = $ConfirmOverlay/Center/Dialog/VBox/Sum/Total
@onready var confirm_note: Label = $ConfirmOverlay/Center/Dialog/VBox/Note
@onready var confirm_cancel: Button = $ConfirmOverlay/Center/Dialog/VBox/Buttons/CancelBtn
@onready var confirm_ok: Button = $ConfirmOverlay/Center/Dialog/VBox/Buttons/ConfirmBtn

var _entries: Array = []
var _slots_left := 0
var _slots_max := 0
var _selected_id := ""
var _qty := 1
var _pending: Dictionary = {}
var _notice := ""
var _notice_id := 0
var _fade_tween: Tween
## Lần bấm gần nhất là phím hay chuột: dùng chuột thì không vẽ viền chọn.
var _by_keyboard := false


## Dòng gợi ý phím ở chân bảng: cảm ứng không dùng tới.
func _refresh_key_hint() -> void:
	($Cabinet/Hint as CanvasItem).visible = not TWFTouch.is_active()


func _ready() -> void:
	add_to_group(&"esc_menu_blocker")    # đang mở sạp thì Esc không bật menu Cài đặt
	visible = false
	confirm_overlay.visible = false
	_refresh_key_hint()
	TWFSettings.add_keybind_listener(_refresh_key_hint)
	for tray: TWFFishTray in trays:
		tray.fish_selected.connect(_on_fish_selected)
	close_btn.pressed.connect(_request_close)
	qty_minus_btn.pressed.connect(func() -> void: _set_qty(_qty - 1))
	qty_plus_btn.pressed.connect(func() -> void: _set_qty(_qty + 1))
	qty_max_btn.pressed.connect(func() -> void: _set_qty(int(_find_selected().get("free", 1))))
	sell_btn.pressed.connect(_sell_selected)
	sell_all_btn.pressed.connect(func() -> void: _ask(FishBuyerData.plan_all(_entries, _slots_left)))
	confirm_cancel.pressed.connect(_cancel_confirm)
	confirm_ok.pressed.connect(_confirm_sale)
	gauge.mouse_entered.connect(gauge_tip.show)
	gauge.mouse_exited.connect(gauge_tip.hide)


# ---------------------------------------------------------------- Mở / đóng / nhận dữ liệu
func open_panel() -> void:
	_selected_id = ""
	_qty = 1
	_notice = ""
	_by_keyboard = false
	gauge_tip.hide()
	_close_confirm()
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
	_entries = d.entries
	_slots_left = int(d.slots_left)
	_slots_max = int(d.slots_max)
	title_label.text = String(d.stall_name)
	gold_label.text = TWFUI.fmt_int(int(d.gold))
	gauge_tip_label.text = String(d.refill_text)
	_keep_or_move_selection()
	for i in trays.size():
		var tray := trays[i] as TWFFishTray
		tray.visible = i < _entries.size()
		if tray.visible:
			tray.setup(_entries[i], String(_entries[i].id) == _selected_id, _slots_left > 0)
	_refresh_detail()
	if is_visible_in_tree() and not confirm_overlay.visible:
		_focus_selected()


## Báo một dòng ngay trên nút bán, tự trở lại dòng trạng thái thường sau vài giây.
func show_notice(text: String) -> void:
	_notice = text
	_notice_id += 1
	var id := _notice_id
	_refresh_detail()
	await get_tree().create_timer(NOTICE_TIME).timeout
	if id == _notice_id and _notice != "":
		_notice = ""
		_refresh_detail()


# ---------------------------------------------------------------- Chọn cá
## Giữ loài đang chọn nếu còn cá; nếu không thì sang loài kế bên bán được, cuối cùng mới tới cá giữ cho nhiệm vụ.
func _keep_or_move_selection() -> void:
	if int(_find_selected().get("have", 0)) > 0:
		return
	var at := _entries.find_custom(func(e: Dictionary) -> bool: return String(e.id) == _selected_id)
	_selected_id = ""
	_qty = 1
	for key: String in ["free", "have"]:
		for e: Dictionary in _entries.slice(at + 1) + _entries.slice(0, at + 1):
			if int(e[key]) > 0:
				_selected_id = String(e.id)
				return


func _on_fish_selected(id: String) -> void:
	if id == _selected_id:
		return
	_selected_id = id
	_qty = 1
	_notice = ""
	for tray: TWFFishTray in trays:
		if tray.visible:
			tray.set_selected(String(tray.entry.id) == id)
	_refresh_detail()


func _find_selected() -> Dictionary:
	for e: Dictionary in _entries:
		if String(e.id) == _selected_id:
			return e
	return {}


# ---------------------------------------------------------------- Mặt quầy, thước giá đủ, cái cân
func _refresh_detail() -> void:
	var e := _find_selected()
	var free := int(e.get("free", 0))
	_qty = clampi(_qty, 1, maxi(1, free))
	var count := _qty if free > 0 else 0
	var gold := FishBuyerData.quote(e.price, e.low_price, count, _slots_left) if count > 0 else 0

	_refresh_gauge(count)
	scale_view.weigh(e.get("icon"), count, gold)
	_refresh_info(e)
	price_row.modulate.a = 0.0 if e.is_empty() else 1.0
	total_label.text = "%s vàng" % TWFUI.fmt_int(gold)
	qty_value_label.text = "×%d" % count
	_set_enabled(qty_minus_btn, count > 1)
	_set_enabled(qty_plus_btn, count > 0 and count < free)
	_set_enabled(qty_max_btn, count > 0 and count < free)
	_set_enabled(sell_btn, count > 0)
	_set_enabled(sell_all_btn, _entries.any(func(o: Dictionary) -> bool: return int(o.free) > 0))
	var status := _status_of(e, count)
	status_label.text = status[0]
	status_label.add_theme_color_override("font_color", status[1])


## Vạch cam là chỗ đã dùng, vạch viền vàng là chỗ sẽ dùng nếu bán số cá đang chọn.
func _refresh_gauge(count: int) -> void:
	var used := _slots_max - _slots_left
	for i in pips.size():
		var pip := pips[i] as Control
		pip.visible = i < _slots_max
		pip.add_theme_stylebox_override("panel", pip_used if i < used else (pip_pending if i < used + count else pip_free))
	gauge_label.text = "Còn thu mua %d con giá đủ" % _slots_left if _slots_left > 0 else "Sạp đầy cá, chỉ trả nửa giá"
	gauge_label.add_theme_color_override("font_color", GAUGE_COLOR if _slots_left > 0 else GAUGE_FULL)


func _refresh_info(e: Dictionary) -> void:
	detail_kind.visible = not e.is_empty()
	stats_box.visible = not e.is_empty()
	if e.is_empty():
		detail_name.text = "Hết cá để bán" if _notice != "" else "Túi chưa có cá"
		lore_label.text = "Câu cá ở các hồ trong rừng Mộc rồi mang ra đây bán."
		return
	detail_name.text = String(e.name)
	detail_kind.text = String(e.rarity_name)
	detail_kind.add_theme_color_override("font_color", TWFFishTray.RARITY_COLOR[int(e.rarity)][0])
	lore_label.text = String(e.lore)
	var quest := String(e.quest)
	_set_row("Have", "%d con" % int(e.have))
	_set_row("Held", "%d con" % int(e.held), quest != "")
	_set_row("Free", "%d con" % int(e.free), quest != "")
	_set_row("Price", "%d vàng" % int(e.price))
	_set_row("Low", "%d vàng" % int(e.low_price), int(e.free) > _slots_left)
	quest_line.visible = quest != ""
	quest_line.text = "Nhiệm vụ: %s" % quest


func _set_row(row: String, value: String, shown := true) -> void:
	var label := stats_rows.get_node(row) as Label
	label.text = value
	label.visible = shown
	(stats_rows.get_node(row + "Key") as Control).visible = shown


## Dòng trạng thái trên nút bán: [chữ, màu].
func _status_of(e: Dictionary, count: int) -> Array:
	if _notice != "":
		return [_notice, UP]
	if e.is_empty():
		return ["Bạn chưa có con cá nào để bán.", INK_MUTED]
	if count == 0:
		var have := int(e.have)
		return ["%s đang giữ cho nhiệm vụ." % ("Cả %d con" % have if have > 1 else "Con này"), DOWN]
	var full := mini(count, _slots_left)
	if full == count:
		return ["%d con × %d vàng" % [count, int(e.price)], INK_MUTED]
	if full == 0:
		return ["%d con × %d vàng (nửa giá)" % [count, int(e.low_price)], INK_MUTED]
	return ["%d con giá đủ, %d con nửa giá" % [full, count - full], INK_MUTED]


func _set_qty(value: int) -> void:
	var grew := value > _qty
	_qty = value
	_notice = ""
	_refresh_detail()
	if get_viewport().gui_get_focus_owner() == null:    # nút vừa bấm đã chạm giới hạn nên bị khóa
		(sell_btn if grew else qty_plus_btn).grab_focus(not _by_keyboard)


# ---------------------------------------------------------------- Bán
## Cá Thường bán ngay; cá hiếm thì hỏi lại một lần.
func _sell_selected() -> void:
	var e := _find_selected()
	if int(e.get("free", 0)) <= 0:
		return
	if int(e.rarity) > 0:
		_ask([{"entry": e, "count": _qty, "gold": FishBuyerData.quote(e.price, e.low_price, _qty, _slots_left)}])
	else:
		_sell({String(e.id): _qty})


## plan: [{ entry, count, gold }]
func _ask(plan: Array) -> void:
	if plan.is_empty():
		return
	var total := 0
	_pending = {}
	for i in confirm_rows.size():
		var row := confirm_rows[i] as Control
		row.visible = i < plan.size()
		if not row.visible:
			continue
		var e: Dictionary = plan[i].entry
		(row.get_node("Line/Icon") as TextureRect).texture = e.icon
		(row.get_node("Line/Name") as Label).text = "%s ×%d" % [e.name, plan[i].count]
		(row.get_node("Line/Gold") as Label).text = TWFUI.fmt_int(plan[i].gold)
		total += int(plan[i].gold)
		_pending[String(e.id)] = int(plan[i].count)
	var held := 0
	for e: Dictionary in _entries:
		held += int(e.held)
	confirm_total.text = "Nhận %s vàng." % TWFUI.fmt_int(total)
	confirm_note.visible = plan.size() > 1 and held > 0
	confirm_note.text = "Chừa lại %d con cho nhiệm vụ." % held
	confirm_overlay.visible = true
	confirm_ok.grab_focus(not _by_keyboard)


func _close_confirm() -> void:
	confirm_overlay.visible = false
	_pending = {}


func _cancel_confirm() -> void:
	_close_confirm()
	_focus_selected()


func _confirm_sale() -> void:
	var orders := _pending
	_close_confirm()
	_sell(orders)


func _sell(orders: Dictionary) -> void:
	_qty = 1
	if not orders.is_empty():
		sell_requested.emit(orders)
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
	if e.is_action_pressed(&"ui_accept") and not confirm_overlay.visible \
			and get_viewport().gui_get_focus_owner() is TWFFishTray:
		_sell_selected()
		get_viewport().set_input_as_handled()


func _unhandled_input(e: InputEvent) -> void:
	if not is_visible_in_tree():
		return
	if e.is_action_pressed(&"ui_cancel"):
		if confirm_overlay.visible:
			_cancel_confirm()
		else:
			_request_close()
		get_viewport().set_input_as_handled()
		return
	# Chặn các phím tắt mở Sổ / Bản đồ khi đang mở sạp
	for a in [&"open_book", &"open_map"]:
		if e.is_action_pressed(a):
			get_viewport().set_input_as_handled()


## Đi theo từng hàng: nút Đóng → bốn khay → số lượng → hai nút bán. Nút đang khóa được bỏ qua.
func _move_focus(dir: Vector2i) -> void:
	var from := get_viewport().gui_get_focus_owner()
	if confirm_overlay.visible:
		(confirm_cancel if from == confirm_ok else confirm_ok).grab_focus()
		return
	var rows: Array[Array] = []
	for r: Array in [[close_btn], trays, [qty_minus_btn, qty_plus_btn, qty_max_btn], [sell_btn, sell_all_btn]]:
		var usable := r.filter(func(b: Button) -> bool: return b.is_visible_in_tree() and b.focus_mode != FOCUS_NONE)
		if not usable.is_empty():
			rows.append(usable)
	var y := rows.find_custom(func(r: Array) -> bool: return r.has(from))
	if y < 0:
		_focus_selected()
		return
	if dir.x != 0:
		var x := rows[y].find(from) + dir.x
		if x >= 0 and x < rows[y].size():
			(rows[y][x] as Control).grab_focus()
		return
	if y + dir.y < 0 or y + dir.y >= rows.size():
		return
	var next_row := rows[y + dir.y]
	if next_row[0] is TWFFishTray:
		_focus_selected()
	elif next_row.has(sell_btn):
		sell_btn.grab_focus()
	else:
		_nearest_in(next_row, from).grab_focus()


static func _nearest_in(row: Array, from: Control) -> Control:
	var x := from.get_global_rect().get_center().x
	var best: Control = row[0]
	for c: Control in row:
		if absf(c.get_global_rect().get_center().x - x) < absf(best.get_global_rect().get_center().x - x):
			best = c
	return best


func _focus_selected() -> void:
	for tray: TWFFishTray in trays:
		if tray.visible and not tray.disabled and String(tray.entry.id) == _selected_id:
			tray.grab_focus(not _by_keyboard)
			return
	close_btn.grab_focus(not _by_keyboard)


## Nút khóa không nhận phím; nếu đang đứng ở nút vừa bị khóa thì phím tiếp theo quay về khay đang chọn.
func _set_enabled(btn: Button, on: bool) -> void:
	btn.disabled = not on
	btn.focus_mode = FOCUS_ALL if on else FOCUS_NONE
