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
const _FONT_BOLD := preload("res://ui/theme/font_body_fira_700.tres")

signal equip_requested(item_id: String)
signal unequip_requested(slot_key: String)
signal lock_toggled(item_id: String)
signal use_requested(item_id: String)
signal item_interacted(item_id: String)
signal tab_changed(tab_name: String)
signal closed

const ITEM_SLOT := preload("res://ui/scenes/equipment/item_slot.tscn")
const POPUP_TEX := preload("res://assets/ui/Man_00_SoPhuThuy_Chung/BK_Tooltip_Panel.png")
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
@onready var quick_hint: Label = get_node_or_null("Right/QuickBar/Hint")
@onready var tooltip: TWFItemTooltip = $Tooltip

var _data: Dictionary = {}
var _slot_filter := ""
var _equip_slots := {}     # slot_key -> TWFItemSlot
var _stat_rows := {}       # stat_key -> TWFStatRow
var _action_popup: PanelContainer
var _action_title: Label
var _action_sub: Label
var _action_buttons: VBoxContainer
var _selected_slot: TWFItemSlot = null
var _selected_item: Dictionary = {}

func _ready() -> void:
	TWFUI.fit_control_centered(self, TWFUI.screen_size(self))
	get_viewport().size_changed.connect(func(): TWFUI.fit_control_centered(self, TWFUI.screen_size(self)))
	book.tab_pressed.connect(func(t: String): _close_action_popup(); tab_changed.emit(t))
	for k in SLOT_KEYS:
		var s: TWFItemSlot = get_node("Left/Slots/" + k)
		_equip_slots[k] = s
		s.clicked.connect(_on_equipped_clicked)
		s.hovered.connect(_on_hover)
	for k in STAT_KEYS:
		_stat_rows[k] = get_node("Left/Stats/" + k)
	for b in filters.get_children():
		var fkey := String(b.get_meta("filter", b.get_meta("slot", "")))
		b.pressed.connect(_on_filter.bind(fkey))
	sort_button.item_selected.connect(func(_i): _close_action_popup(); _rebuild_grid())
	$Left/Resist/More.pressed.connect(func(): popover.visible = not popover.visible)
	popover.visible = false
	tooltip.visible = false
	_build_action_popup()
	_refresh_quick_hint()
	TWFSettings.add_keybind_listener(_refresh_quick_hint)
	visibility_changed.connect(func():
		if not is_visible_in_tree():
			_close_action_popup())

func _refresh_quick_hint() -> void:
	if quick_hint == null:
		return
	var k1 := TWFSkillSlot.key_label(QuickSlots.ACTIONS[0])
	var k2 := TWFSkillSlot.key_label(QuickSlots.ACTIONS[1])
	quick_hint.text = "Kéo bình thuốc vào ô để dùng bằng phím %s / %s. Chuột phải để gỡ." % [
		k1 if k1 != "" else "1", k2 if k2 != "" else "2"
	]

func _build_action_popup() -> void:
	_action_popup = PanelContainer.new()
	_action_popup.name = "ActionPopup"
	_action_popup.visible = false
	_action_popup.z_index = 25
	_action_popup.custom_minimum_size = Vector2(256, 0)
	var sb := StyleBoxTexture.new()
	sb.texture = POPUP_TEX
	sb.texture_margin_left = 18.0
	sb.texture_margin_top = 18.0
	sb.texture_margin_right = 18.0
	sb.texture_margin_bottom = 18.0
	sb.content_margin_left = 18.0
	sb.content_margin_top = 14.0
	sb.content_margin_right = 18.0
	sb.content_margin_bottom = 16.0
	_action_popup.add_theme_stylebox_override("panel", sb)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 8)
	_action_popup.add_child(vbox)

	_action_title = Label.new()
	_action_title.theme_type_variation = &"InkHeading"
	_action_title.add_theme_font_size_override("font_size", 20)
	_action_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vbox.add_child(_action_title)

	_action_sub = Label.new()
	_action_sub.theme_type_variation = &"InkSmall"
	_action_sub.add_theme_font_size_override("font_size", 15)
	vbox.add_child(_action_sub)

	var sep := HSeparator.new()
	vbox.add_child(sep)

	_action_buttons = VBoxContainer.new()
	_action_buttons.add_theme_constant_override("separation", 6)
	vbox.add_child(_action_buttons)

	add_child(_action_popup)

func _make_popup_button(label_text: String, primary: bool, disabled_btn: bool, cb: Callable) -> Button:
	var btn := Button.new()
	btn.text = label_text
	btn.disabled = disabled_btn
	btn.custom_minimum_size = Vector2(216, 40)
	btn.mouse_default_cursor_shape = Control.CURSOR_ARROW if disabled_btn else Control.CURSOR_POINTING_HAND
	btn.add_theme_font_size_override("font_size", 18)
	btn.add_theme_font_override("font", _FONT_BOLD)
	var bg := StyleBoxFlat.new()
	bg.corner_radius_top_left = 6
	bg.corner_radius_top_right = 6
	bg.corner_radius_bottom_left = 6
	bg.corner_radius_bottom_right = 6
	bg.border_width_left = 2
	bg.border_width_top = 2
	bg.border_width_right = 2
	bg.border_width_bottom = 2
	if disabled_btn:
		bg.bg_color = Color(0.55, 0.50, 0.44, 0.45)
		bg.border_color = Color(0.45, 0.39, 0.32, 0.6)
		btn.add_theme_color_override("font_disabled_color", Color(0.42, 0.22, 0.18, 0.95))
	elif primary:
		bg.bg_color = Color(0.24, 0.39, 0.22, 0.95)
		bg.border_color = Color(0.68, 0.56, 0.30, 0.95)
		btn.add_theme_color_override("font_color", Color(0.98, 0.94, 0.84, 1.0))
		btn.add_theme_color_override("font_hover_color", Color(1.0, 0.98, 0.90, 1.0))
	else:
		bg.bg_color = Color(0.32, 0.25, 0.19, 0.88)
		bg.border_color = Color(0.55, 0.45, 0.32, 0.85)
		btn.add_theme_color_override("font_color", Color(0.95, 0.90, 0.80, 1.0))
		btn.add_theme_color_override("font_hover_color", Color(1.0, 0.96, 0.88, 1.0))
	var hover_bg := bg.duplicate() as StyleBoxFlat
	hover_bg.bg_color = bg.bg_color.lightened(0.14)
	var pressed_bg := bg.duplicate() as StyleBoxFlat
	pressed_bg.bg_color = bg.bg_color.darkened(0.12)
	btn.add_theme_stylebox_override("normal", bg)
	btn.add_theme_stylebox_override("hover", hover_bg)
	btn.add_theme_stylebox_override("pressed", pressed_bg)
	btn.add_theme_stylebox_override("disabled", bg)
	if not disabled_btn:
		btn.pressed.connect(func():
			_close_action_popup()
			cb.call())
	return btn

func _open_action_popup(s: TWFItemSlot, is_equipped_slot: bool) -> void:
	var item := s.item
	if item.is_empty():
		return
	var id := String(item.get("id", ""))
	var is_eq: bool = item.get("is_equipment", true)
	var can_use: bool = item.get("can_use", false)
	if not is_eq and not can_use:
		_close_action_popup()
		return

	_selected_slot = s
	_selected_item = item
	tooltip.visible = false
	for c in _action_buttons.get_children():
		_action_buttons.remove_child(c)
		c.queue_free()

	_action_title.text = String(item.get("name", ""))
	var player_lv: int = int(_data.get("level", 1))

	if is_eq:
		var slot_name: String = TWFItemTooltip.SLOT_NAME.get(String(item.get("slot", "")), "")
		_action_sub.text = "Đang trang bị · %s" % slot_name if is_equipped_slot else "Trang bị · %s" % slot_name
		if is_equipped_slot:
			var slot_key := String(item.get("slot", ""))
			_action_buttons.add_child(_make_popup_button("Tháo trang bị", true, false, func():
				unequip_requested.emit(slot_key)))
		else:
			var req: int = int(item.get("req_level", 1))
			var lv_ok := player_lv >= req
			var lbl := "Mặc trang bị" if lv_ok else "Mặc (Cần Cấp %d)" % req
			_action_buttons.add_child(_make_popup_button(lbl, true, not lv_ok, func():
				equip_requested.emit(id)))
		var locked: bool = bool(item.get("locked", false))
		_action_buttons.add_child(_make_popup_button("Mở khoá" if locked else "Khoá trang bị", false, false, func():
			lock_toggled.emit(id)))
		_preview_equipment_stats(item)
	else:
		var cnt: int = int(item.get("count", 1))
		_action_sub.text = "Vật phẩm tiêu hao · ×%d" % cnt
		_action_buttons.add_child(_make_popup_button("Dùng ngay", true, false, func():
			use_requested.emit(id)))
		var k1 := TWFSkillSlot.key_label(QuickSlots.ACTIONS[0])
		var k2 := TWFSkillSlot.key_label(QuickSlots.ACTIONS[1])
		_action_buttons.add_child(_make_popup_button("Gán ô nhanh [%s]" % (k1 if k1 != "" else "1"), false, false, func():
			QuickSlots.set_id(0, StringName(id))))
		_action_buttons.add_child(_make_popup_button("Gán ô nhanh [%s]" % (k2 if k2 != "" else "2"), false, false, func():
			QuickSlots.set_id(1, StringName(id))))

	_action_popup.modulate.a = 0.0
	_action_popup.visible = true
	_action_popup.size = Vector2(256, 0)
	_action_popup.reset_size()
	await get_tree().process_frame
	if not is_instance_valid(_action_popup) or not _action_popup.visible or not is_instance_valid(s):
		return
	_action_popup.size = Vector2(256, 0)
	_action_popup.reset_size()
	var slot_w := book.control_width_in_page(s, self)
	var at := book.control_to_page_local(s, self) + Vector2(slot_w + 14.0, -8.0)
	var parent_size := size
	if at.x + _action_popup.size.x > parent_size.x - 16.0:
		at.x = book.control_to_page_local(s, self).x - _action_popup.size.x - 14.0
	at.x = clampf(at.x, 16.0, parent_size.x - _action_popup.size.x - 16.0)
	at.y = clampf(at.y, 16.0, parent_size.y - _action_popup.size.y - 16.0)
	_action_popup.position = at
	_action_popup.modulate.a = 1.0

func _close_action_popup() -> void:
	if _action_popup:
		_action_popup.visible = false
	_selected_slot = null
	_selected_item = {}
	for k in STAT_KEYS:
		if _stat_rows.has(k):
			_stat_rows[k].clear_preview()

func _preview_equipment_stats(item: Dictionary) -> void:
	for k in STAT_KEYS:
		_stat_rows[k].clear_preview()
	if not item.get("is_equipment", true) or item.get("equipped", false):
		return
	var cur: Dictionary = (_data.get("equipped", {}) as Dictionary).get(item.get("slot", ""), {})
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

func _on_filter(filter_key: String) -> void:
	_close_action_popup()
	_slot_filter = filter_key
	for b in filters.get_children():
		var fkey := String(b.get_meta("filter", b.get_meta("slot", "")))
		b.set_pressed_no_signal(fkey == filter_key)
	_rebuild_grid()

func _match_filter(it: Dictionary) -> bool:
	if _slot_filter == "":
		return true
	var cat: String = it.get("category", "equipment" if it.get("is_equipment", true) else "material")
	if _slot_filter == "quest":
		return cat == "quest" or cat == "key"
	return cat == _slot_filter

func _sorted_items() -> Array:
	var items: Array = (_data.get("items", []) as Array).filter(_match_filter)
	var cat_order := {"equipment": 0, "consumable": 1, "quest": 2, "key": 2, "material": 3}
	var rarity_order := {"legendary": 0, "epic": 1, "rare": 2, "common": 3}
	match sort_button.selected:
		0: # Loại: Trang bị -> Tiêu hao -> Nhiệm vụ -> Nguyên liệu
			items.sort_custom(func(a, b):
				var ca: int = cat_order.get(a.get("category", "material"), 9)
				var cb: int = cat_order.get(b.get("category", "material"), 9)
				if ca != cb:
					return ca < cb
				var ra: int = rarity_order.get(a.get("rarity", "common"), 9)
				var rb: int = rarity_order.get(b.get("rarity", "common"), 9)
				return ra < rb if ra != rb else String(a.get("name", "")) < String(b.get("name", "")))
		1: # Độ hiếm
			items.sort_custom(func(a, b):
				var ra: int = rarity_order.get(a.get("rarity", "common"), 9)
				var rb: int = rarity_order.get(b.get("rarity", "common"), 9)
				return ra < rb if ra != rb else String(a.get("name", "")) < String(b.get("name", "")))
		2: # Số lượng giảm dần
			items.sort_custom(func(a, b):
				var qa: int = int(a.get("count", 1))
				var qb: int = int(b.get("count", 1))
				return qa > qb if qa != qb else String(a.get("name", "")) < String(b.get("name", "")))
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
		s.drag_enabled = true              # kéo bình thuốc ra ô dùng nhanh Q / E
		s.clicked.connect(_on_item_clicked)
		s.hovered.connect(_on_hover)
	count_label.text = "%d / %d" % [(_data.get("items", []) as Array).size(), _data.get("capacity", 40)]

func _on_item_clicked(s: TWFItemSlot, button: MouseButton) -> void:
	if s.item.is_empty():
		return
	var id := String(s.item.id)
	var is_eq: bool = s.item.get("is_equipment", true)
	var can_use: bool = s.item.get("can_use", false)
	item_interacted.emit(id)
	# item_interacted có thể rebuild grid nếu vật phẩm đang có nhãn NEW → tìm lại slot mới theo id.
	var target_slot := s
	if not is_instance_valid(target_slot) or target_slot.is_queued_for_deletion():
		target_slot = _find_grid_slot(id)
	if target_slot == null or target_slot.item.is_empty():
		return
	if is_eq:
		if button == MOUSE_BUTTON_RIGHT:
			_close_action_popup()
			lock_toggled.emit(id)
			return
		if button == MOUSE_BUTTON_LEFT:
			_open_action_popup(target_slot, false)
	elif button == MOUSE_BUTTON_LEFT and can_use:
		_open_action_popup(target_slot, false)

func _find_grid_slot(id: String) -> TWFItemSlot:
	for c in grid.get_children():
		var slot := c as TWFItemSlot
		if slot and String(slot.item.get("id", "")) == id:
			return slot
	return null

func _on_equipped_clicked(s: TWFItemSlot, button: MouseButton) -> void:
	if s.item.is_empty():
		return
	var id := String(s.item.get("id", ""))
	if button == MOUSE_BUTTON_RIGHT and id != "":
		_close_action_popup()
		lock_toggled.emit(id)
		return
	if button == MOUSE_BUTTON_LEFT:
		_open_action_popup(s, true)

## Rê chuột: hiện tooltip và xem trước thay đổi chỉ số (nếu là trang bị).
func _on_hover(s: TWFItemSlot, on: bool) -> void:
	if _action_popup and _action_popup.visible:
		tooltip.visible = false
		return
	for k in STAT_KEYS: _stat_rows[k].clear_preview()
	if not on or s.item.is_empty():
		tooltip.visible = false
		return
	var item := s.item
	var cur: Dictionary = {}
	var cmp: Array = []
	if item.get("is_equipment", true):
		cur = (_data.get("equipped", {}) as Dictionary).get(item.get("slot", ""), {})
		if not item.get("equipped", false):
			_preview_equipment_stats(item)
			cmp = TWFStatFormat.compare_entries(item.get("cmp_entries", {}), cur.get("cmp_entries", {}))
	var slot_w := book.control_width_in_page(s, self)
	tooltip.show_item(item, _data.get("level", 1), cur.get("name", ""), cmp, book.control_to_page_local(s, self) + Vector2(slot_w + 22.0, -12.0))

func _num(v: float) -> String:
	return TWFStatFormat.fmt_num(v)

func _input(e: InputEvent) -> void:
	if not is_visible_in_tree() or _action_popup == null or not _action_popup.visible:
		return
	if e.is_action_pressed("ui_cancel"):
		_close_action_popup()
		get_viewport().set_input_as_handled()
		return
	var mb := e as InputEventMouseButton
	if mb and mb.pressed and (mb.button_index == MOUSE_BUTTON_LEFT or mb.button_index == MOUSE_BUTTON_RIGHT):
		if _action_popup.get_global_rect().has_point(mb.global_position):
			return
		var hit_same := _selected_slot != null and is_instance_valid(_selected_slot) \
			and _selected_slot.get_global_rect().has_point(mb.global_position)
		_close_action_popup()
		if hit_same:
			get_viewport().set_input_as_handled()

func _unhandled_input(e: InputEvent) -> void:
	if not is_visible_in_tree(): return
	if e.is_action_pressed("ui_cancel"):
		closed.emit()
		get_viewport().set_input_as_handled()
