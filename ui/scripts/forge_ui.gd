## Giao diện lò rèn: thanh tab theo ô trang bị ở trên, lưới món đã có bản thiết kế bên trái, nguyên liệu và nút rèn bên phải.
## Không gọi autoload gameplay: nhận dữ liệu qua set_data(d), phát signal lên ForgeBinder.
## d = { forge_name, gold, entries: [{ id, name, icon, lore, slot, slot_name, rarity, lines, fee, can_afford,
##       crafted, can_craft, materials: [{ name, icon, have, need }] }] }
## Chuột trái chọn, Esc đóng. Mũi tên và Enter cũng dùng được.
extends Control
class_name TWFForgeUI

signal craft_requested(item_id: StringName, equip_now: bool)
signal closed

const CARD := preload("res://ui/scenes/forge/forge_card.tscn")
const ROW := preload("res://ui/scenes/forge/forge_material_row.tscn")
const RARITY_META := {
	"common": ["Thường", "#5b4c3d"], "rare": ["Hiếm", "#24538c"],
	"epic": ["Sử thi", "#5b34a0"], "legendary": ["Huyền thoại", "#8a5200"],
}
const PRICE_OK := Color("#6d4208")
const PRICE_LACKING := Color("#b3261a")
const NOTICE_TIME := 2.6

@onready var title: Label = $Panel/Title
@onready var tabs: HBoxContainer = $Panel/Tabs/Row
@onready var tab_tip: Control = $Panel/TabTip
@onready var tab_tip_label: Label = $Panel/TabTip/Label
@onready var scroll: ScrollContainer = $Panel/Scroll
@onready var grid: GridContainer = $Panel/Scroll/Margin/Grid
@onready var empty_label: Label = $Panel/Empty
@onready var detail: Control = $Panel/Detail
@onready var name_label: Label = $Panel/Detail/Name
@onready var kind_label: Label = $Panel/Detail/Kind
@onready var stats_label: Label = $Panel/Detail/Stats
@onready var lore_label: Label = $Panel/Detail/Lore
@onready var rows: VBoxContainer = $Panel/Detail/Materials/Rows
@onready var fee_label: Label = $Panel/Detail/Fee/Row/Amount
@onready var status_label: Label = $Panel/Detail/Status
@onready var craft_btn: Button = $Panel/Detail/Buttons/Craft
@onready var craft_equip_btn: Button = $Panel/Detail/Buttons/CraftEquip
@onready var gold_label: Label = $Panel/Gold/Row/Amount
@onready var close_btn: Button = $Panel/Hints/Close

var _data: Dictionary = {}
var _slot := "all"
var _selected: StringName = &""
var _notice_id := 0


func _ready() -> void:
	add_to_group(&"esc_menu_blocker")    # đang mở lò rèn thì Esc không bật menu Cài đặt
	visible = false
	close_btn.pressed.connect(closed.emit)
	craft_btn.pressed.connect(func() -> void: craft_requested.emit(_selected, false))
	craft_equip_btn.pressed.connect(func() -> void: craft_requested.emit(_selected, true))
	for tab: Button in tabs.get_children():
		tab.pressed.connect(_set_tab.bind(String(tab.get_meta("slot"))))


func open_panel(d: Dictionary) -> void:
	_selected = &""
	_slot = "all"
	visible = true
	modulate.a = 0.0
	create_tween().tween_property(self, "modulate:a", 1.0, 0.2)
	set_data(d)


func close_panel() -> void:
	visible = false


func set_data(d: Dictionary) -> void:
	_data = d
	title.text = d.forge_name
	gold_label.text = TWFUI.fmt_int(d.gold)
	_set_tab(_slot)


## Báo một dòng ngay trên nút rèn, vài giây sau trở lại dòng trạng thái thường.
func show_notice(text: String) -> void:
	_notice_id += 1
	var id := _notice_id
	status_label.text = text
	await get_tree().create_timer(NOTICE_TIME).timeout
	if id == _notice_id:
		_refresh_detail()


# ---------------------------------------------------------------- Tab và lưới
func _set_tab(slot: String) -> void:
	_slot = slot
	for tab: Button in tabs.get_children():
		var on := String(tab.get_meta("slot")) == slot
		tab.set_pressed_no_signal(on)
		if on:
			tab_tip_label.text = String(tab.get_meta("label"))
			_place_tip.call_deferred(tab)
	_rebuild_grid()


func _place_tip(tab: Button) -> void:
	tab_tip.reset_size()
	tab_tip.position.x = tabs.get_parent().position.x + tabs.position.x + tab.position.x + (tab.size.x - tab_tip.size.x) * 0.5


## Món rèn được ngay đứng trước, món đã rèn đứng cuối.
func _rebuild_grid() -> void:
	for c in grid.get_children():
		grid.remove_child(c)
		c.queue_free()
	var shown: Array = _data.entries.filter(func(e: Dictionary) -> bool: return _slot == "all" or e.slot == _slot)
	var order := func(e: Dictionary) -> int: return 0 if e.can_craft else (2 if e.crafted else 1)
	for rank in 3:
		for e: Dictionary in shown:
			if order.call(e) == rank:
				var card := CARD.instantiate() as TWFForgeCard
				grid.add_child(card)
				card.setup(e)
				card.pressed.connect(_select.bind(e.id))
				card.focus_entered.connect(_select.bind(e.id))
	empty_label.visible = shown.is_empty()
	var cards := grid.get_children()
	if cards.is_empty():
		_select(&"")
		return
	var at := maxi(cards.find_custom(func(c: TWFForgeCard) -> bool: return c.entry.id == _selected), 0)
	(cards[at] as Control).grab_focus(true)
	_select(cards[at].entry.id)


func _select(id: StringName) -> void:
	_selected = id
	for card: TWFForgeCard in grid.get_children():
		card.set_selected(card.entry.id == id)
	_notice_id += 1
	_refresh_detail()


# ---------------------------------------------------------------- Bảng bên phải
func _refresh_detail() -> void:
	var at: int = _data.entries.find_custom(func(x: Dictionary) -> bool: return x.id == _selected)
	detail.visible = at >= 0
	if at < 0:
		return
	var e: Dictionary = _data.entries[at]
	var meta: Array = RARITY_META[e.rarity]
	name_label.text = e.name
	kind_label.text = "%s · %s" % [meta[0], e.slot_name]
	kind_label.add_theme_color_override("font_color", Color(meta[1]))
	stats_label.text = "\n".join(PackedStringArray(e.lines))
	lore_label.text = e.lore
	for r in rows.get_children():
		rows.remove_child(r)
		r.queue_free()
	for m: Dictionary in e.materials:
		var row := ROW.instantiate() as TWFForgeMaterialRow
		rows.add_child(row)
		row.setup(m)
	fee_label.text = TWFUI.fmt_int(e.fee)
	fee_label.add_theme_color_override("font_color", PRICE_OK if e.can_afford else PRICE_LACKING)
	status_label.text = "Đã rèn món này." if e.crafted else ("" if e.can_craft else
		("Chưa đủ nguyên liệu." if e.can_afford else "Chưa đủ vàng hoặc nguyên liệu."))
	for b: Button in [craft_btn, craft_equip_btn]:
		b.disabled = not e.can_craft
		b.focus_mode = FOCUS_ALL if e.can_craft else FOCUS_NONE


# ---------------------------------------------------------------- Bàn phím
func _unhandled_input(e: InputEvent) -> void:
	if not is_visible_in_tree():
		return
	if e.is_action_pressed(&"ui_cancel"):
		closed.emit()
	elif not (e.is_action(&"open_book") or e.is_action(&"open_map")):
		return
	get_viewport().set_input_as_handled()
