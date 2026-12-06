## Sổ phù thủy – trang Túi đồ / Trang bị.
## Binder đổ dữ liệu bằng set_data(d):
## d = {
##   name, level, xp, xp_needed,
##   stats: { key: {text, frac, raw} }   key: hp mp st crit atk def spd cdr
##   resist: { kim|moc|thuy|hoa|tho: float 0..1 },
##   equipped: { head|chest|gloves|boots|ring|amulet: item },
##   items: [item…], capacity: int }
## item = { id, name, slot, rarity, level, req_level, upgrade, icon, equipped, locked, new,
##          lines: [String], mods: {stat_key: float}, lore }
extends Control
class_name TWFEquipmentScreen

signal equip_requested(item_id: String)
signal unequip_requested(slot_key: String)
signal lock_toggled(item_id: String)
signal tab_changed(tab_name: String)
signal closed

const ITEM_SLOT := preload("res://ui/scenes/equipment/item_slot.tscn")
const SLOT_KEYS := ["head", "chest", "gloves", "boots", "ring", "amulet"]
const STAT_KEYS := ["hp", "mp", "st", "crit", "atk", "def", "spd", "cdr"]
const ELEMS := ["kim", "moc", "thuy", "hoa", "tho"]

@onready var book: TWFBookFrame = $Book
@onready var level_label: Label = $Left/Level/Label
@onready var xp_fill: TextureProgressBar = $Left/Level/Fill
@onready var xp_text: Label = $Left/Level/Text
@onready var name_label: Label = $Left/Card/Name
@onready var resist_box: HBoxContainer = $Left/Resist/Values
@onready var popover: Control = $Left/ResistPopover
@onready var grid: GridContainer = $Right/Scroll/Grid
@onready var count_label: Label = $Right/Count
@onready var filters: HBoxContainer = $Right/Filters
@onready var sort_button: OptionButton = $Right/Sort
@onready var tooltip: TWFItemTooltip = $Tooltip

var _data: Dictionary = {}
var _slot_filter := ""
var _equip_slots := {}     # slot_key -> TWFItemSlot
var _stat_rows := {}       # stat_key -> TWFStatRow

func _ready() -> void:
	TWFUI.fit_control(self, TWFUI.screen_size(self))
	get_viewport().size_changed.connect(func(): TWFUI.fit_control(self, TWFUI.screen_size(self)))
	book.tab_pressed.connect(func(t: String): tab_changed.emit(t))
	for k in SLOT_KEYS:
		var s: TWFItemSlot = get_node("Left/Slots/" + k)
		_equip_slots[k] = s
		s.clicked.connect(_on_equipped_clicked)
		s.hovered.connect(_on_hover)
	for k in STAT_KEYS:
		_stat_rows[k] = get_node("Left/Stats/" + k)
	for b in filters.get_children():
		b.pressed.connect(_on_filter.bind(String(b.get_meta("slot"))))
	sort_button.item_selected.connect(func(_i): _rebuild_grid())
	$Left/Resist/More.pressed.connect(func(): popover.visible = not popover.visible)
	popover.visible = false
	tooltip.visible = false

func set_data(d: Dictionary) -> void:
	_data = d
	name_label.text = d.get("name", "Phù thủy")
	level_label.text = "Cấp %d" % d.get("level", 1)
	var need: int = d.get("xp_needed", 0)
	xp_fill.value = 100.0 if need <= 0 else 100.0 * d.get("xp", 0) / need
	xp_text.text = "Tối đa" if need <= 0 else "%s / %s KN" % [TWFUI.fmt_int(d.get("xp", 0)), TWFUI.fmt_int(need)]
	var stats: Dictionary = d.get("stats", {})
	for k in STAT_KEYS:
		var st: Dictionary = stats.get(k, {"text": "—", "frac": 0.0})
		_stat_rows[k].set_value(st.text, st.frac)
		_stat_rows[k].clear_preview()
	var res: Dictionary = d.get("resist", {})
	for e in ELEMS:
		var v := float(res.get(e, 0.0))
		(resist_box.get_node(e) as Label).text = "%d%%" % roundi(v * 100.0)
		var row := popover.get_node_or_null("Rows/" + e)
		if row:
			(row.get_node("Value") as Label).text = "%d%%" % roundi(v * 100.0)
			(row.get_node("Bar") as TextureProgressBar).value = v / 0.15 * 100.0
	var eq: Dictionary = d.get("equipped", {})
	for k in SLOT_KEYS:
		_equip_slots[k].setup(eq.get(k, {}))
	_rebuild_grid()

func _on_filter(slot_key: String) -> void:
	_slot_filter = slot_key
	for b in filters.get_children():
		b.set_pressed_no_signal(String(b.get_meta("slot")) == slot_key)
	_rebuild_grid()

func _sorted_items() -> Array:
	var items: Array = (_data.get("items", []) as Array).filter(func(it): return _slot_filter == "" or it.get("slot", "") == _slot_filter)
	var order := {"legendary": 0, "epic": 1, "rare": 2, "common": 3}
	match sort_button.selected:
		0: items.sort_custom(func(a, b): return order.get(a.rarity, 9) < order.get(b.rarity, 9))
		1: items.sort_custom(func(a, b): return a.get("level", 0) > b.get("level", 0))
		2: items.sort_custom(func(a, b): return a.get("new", false) and not b.get("new", false))
	return items

func _rebuild_grid() -> void:
	for c in grid.get_children():
		grid.remove_child(c)
		c.queue_free()
	var items := _sorted_items()
	var cap: int = maxi(_data.get("capacity", 40), items.size())
	var cells := maxi(items.size(), 25) if _slot_filter == "" else maxi(items.size(), 10)
	cells = mini(cells, cap)
	for i in cells:
		var s: TWFItemSlot = ITEM_SLOT.instantiate()
		grid.add_child(s)
		s.setup(items[i] if i < items.size() else {})
		s.clicked.connect(_on_item_clicked)
		s.hovered.connect(_on_hover)
	count_label.text = "%d / %d" % [(_data.get("items", []) as Array).size(), _data.get("capacity", 40)]

func _on_item_clicked(s: TWFItemSlot, button: MouseButton) -> void:
	if s.item.is_empty():
		return
	if button == MOUSE_BUTTON_RIGHT:
		lock_toggled.emit(String(s.item.id))
	elif s.item.get("equipped", false):
		unequip_requested.emit(String(s.item.slot))
	else:
		equip_requested.emit(String(s.item.id))

func _on_equipped_clicked(s: TWFItemSlot, button: MouseButton) -> void:
	if not s.item.is_empty() and button == MOUSE_BUTTON_LEFT:
		unequip_requested.emit(String(s.item.slot))

## Rê chuột: hiện tooltip và xem trước thay đổi chỉ số so với món đang mặc cùng ô.
func _on_hover(s: TWFItemSlot, on: bool) -> void:
	for k in STAT_KEYS: _stat_rows[k].clear_preview()
	if not on or s.item.is_empty():
		tooltip.visible = false
		return
	var item := s.item
	var cur: Dictionary = (_data.get("equipped", {}) as Dictionary).get(item.slot, {})
	var cmp: Array = []
	if not item.get("equipped", false):
		var stats: Dictionary = _data.get("stats", {})
		var keys := {}
		for k in (item.get("mods", {}) as Dictionary): keys[k] = true
		for k in (cur.get("mods", {}) as Dictionary): keys[k] = true
		for k in keys:
			var dv: float = float(item.get("mods", {}).get(k, 0.0)) - float(cur.get("mods", {}).get(k, 0.0))
			if is_zero_approx(dv) or not _stat_rows.has(k):
				continue
			var ref: float = maxf(1.0, float(stats.get(k, {}).get("raw", 0.0)) / maxf(0.01, float(stats.get(k, {}).get("frac", 1.0))))
			var row: TWFStatRow = _stat_rows[k]
			var txt := ("+%s" if dv > 0 else "−%s") % _num(absf(dv))
			row.set_preview(txt, dv / ref)
			cmp.append(["%s %s" % [row.stat_name, txt], dv > 0])
	var slot_w := book.control_width_in_page(s, self)
	tooltip.show_item(item, _data.get("level", 1), cur.get("name", ""), cmp, book.control_to_page_local(s, self) + Vector2(slot_w + 22.0, -12.0))

func _num(v: float) -> String:
	return str(roundi(v)) if is_equal_approx(v, roundf(v)) else "%.1f" % v

func _unhandled_input(e: InputEvent) -> void:
	if not is_visible_in_tree(): return
	if e.is_action_pressed("ui_cancel"):
		closed.emit()
		get_viewport().set_input_as_handled()
