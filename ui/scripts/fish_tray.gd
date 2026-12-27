## Một ô khay đá của sạp cá: vẽ tối đa ba con, nhãn ghi số thật, thẻ tên và giá bên dưới.
extends Button
class_name TWFFishTray

signal fish_selected(id: String)

## Theo FishEntry.Rarity: [màu tên, màu sáng của ô khi được chọn].
const RARITY_COLOR := [
	[Color("#4a4540"), Color("#ffe9b0")],
	[Color("#24466c"), Color("#7cc6ff")],
	[Color("#1c5a3c"), Color("#5fe6a5")],
]
const NAME_EMPTY := Color("#4a3c2e")
const OUTLINE := Color("#ffd977")
const SILHOUETTE := Color(0, 0, 0, 0.42)
## Tâm hàng cá, khoảng cách giữa các con; có nhãn nhiệm vụ thì hạ xuống và xếp sát hơn một chút.
const FISH_CENTER_Y := 154.0
const FISH_STEP := 60.0
const FISH_CENTER_Y_BADGE := 166.0
const FISH_STEP_BADGE := 54.0
const SELECTED_LIFT := 4.0

## Bốn góc của ô đá trong khung nút (khay vẽ theo phối cảnh nên mỗi ô một hình).
@export var outline := PackedVector2Array()
@export var tag_center_x := 138.5
@export var tag_normal: StyleBox
@export var tag_selected: StyleBox
@export var tag_empty: StyleBox

@onready var fishes: Array[Node] = $Fishes.get_children()
@onready var quest_badge: Control = $QuestBadge
@onready var quest_label: Label = $QuestBadge/Row/Label
@onready var count_badge: Control = $CountBadge
@onready var count_label: Label = $CountBadge/Label
@onready var tag: PanelContainer = $Tag
@onready var name_label: Label = $Tag/VBox/Name
@onready var gold_icon: Control = $Tag/VBox/PriceRow/GoldIcon
@onready var old_price: Label = $Tag/VBox/PriceRow/OldPrice
@onready var price_label: Label = $Tag/VBox/PriceRow/Price
@onready var focus_ring: Control = $FocusRing

var entry: Dictionary = {}
var _selected := false
var _shown := 0


func _ready() -> void:
	tag.position.x = tag_center_x - tag.size.x * 0.5
	focus_ring.position.x = tag.position.x
	pressed.connect(_emit_selected)
	focus_entered.connect(_on_focus_entered)
	focus_exited.connect(focus_ring.hide)
	mouse_entered.connect(queue_redraw)
	mouse_exited.connect(queue_redraw)


## full_price: sạp còn chỗ giá đủ. Hết chỗ thì gạch giá cũ, ghi nửa giá.
func setup(p_entry: Dictionary, selected: bool, full_price: bool) -> void:
	entry = p_entry
	var have := int(entry.have)
	var known := bool(entry.known)
	disabled = have == 0
	focus_mode = FOCUS_NONE if disabled else FOCUS_ALL
	mouse_default_cursor_shape = CURSOR_ARROW if disabled else CURSOR_POINTING_HAND

	# Khay trống vẫn để một bóng cá, cho biết đó là chỗ của loài nào.
	_shown = clampi(have, 1, fishes.size())
	for i in fishes.size():
		var fish := fishes[i] as TextureRect
		var shadow := fish.get_node("Shadow") as TextureRect
		fish.visible = i < _shown
		fish.texture = entry.icon
		fish.modulate = SILHOUETTE if disabled else Color.WHITE
		shadow.texture = entry.icon
		shadow.visible = not disabled

	quest_badge.visible = int(entry.held) > 0
	quest_label.text = "Giữ %d cho nhiệm vụ" % int(entry.held)
	count_badge.visible = have > 0
	count_label.text = "×%d" % have

	name_label.text = String(entry.name) if known else "???"
	name_label.add_theme_color_override("font_color", NAME_EMPTY if disabled else _rarity()[0])
	gold_icon.visible = have > 0
	old_price.visible = have > 0 and not full_price
	old_price.text = str(int(entry.price))
	if have > 0:
		price_label.text = str(int(entry.price if full_price else entry.low_price))
	else:
		price_label.text = "Chưa có" if known else "Chưa từng câu được"
	set_selected(selected)


func set_selected(on: bool) -> void:
	_selected = on
	tag.add_theme_stylebox_override("panel", tag_empty if disabled else (tag_selected if on else tag_normal))
	_place_fishes()
	queue_redraw()


func _place_fishes() -> void:
	var has_badge := int(entry.held) > 0
	var center := FISH_CENTER_Y_BADGE if has_badge else FISH_CENTER_Y
	var step := FISH_STEP_BADGE if has_badge else FISH_STEP
	for i in fishes.size():
		var fish := fishes[i] as Control
		var shift := 0.0 if _shown == 1 else (8.0 if i % 2 == 1 else -6.0)
		fish.position = Vector2(size.x * 0.5 + shift, center + (i - (_shown - 1) * 0.5) * step) - fish.size * 0.5
		if _selected:
			fish.position.y -= SELECTED_LIFT


func _draw() -> void:
	if outline.size() < 3 or disabled:
		return
	if _selected:
		draw_colored_polygon(outline, Color(_rarity()[1], 0.34))
		var line := outline.duplicate()
		line.append_array([outline[0], outline[1]])
		draw_polyline(line, OUTLINE, 7.0, true)
	elif is_hovered():
		draw_colored_polygon(outline, Color(1, 1, 1, 0.25))


func _rarity() -> Array:
	return RARITY_COLOR[clampi(int(entry.get("rarity", 0)), 0, RARITY_COLOR.size() - 1)]


func _on_focus_entered() -> void:
	focus_ring.visible = has_focus(true)
	_emit_selected()


func _emit_selected() -> void:
	fish_selected.emit(String(entry.get("id", "")))
