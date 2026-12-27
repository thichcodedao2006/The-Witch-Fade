## Một món bày trên kệ của tiệm: bệ + icon + thẻ tên và giá, kèm nhãn cấp, số còn lại, hết hàng.
extends Button
class_name TWFShopItemCard

signal item_selected(item_id: String)

## Mỗi độ hiếm: [màu tên, màu quầng sáng sau món].
const RARITY_COLOR := {
	"common": [Color("#4a4540"), Color("#ffe9b0")],
	"rare": [Color("#24466c"), Color("#63a8ff")],
	"epic": [Color("#4a2e75"), Color("#b27cff")],
	"legendary": [Color("#6e450a"), Color("#ffc23c")],
}
const PRICE_COLOR := Color("#6d4208")
const PRICE_LACKING := Color("#c01f16")
const NAME_SOLD_OUT := Color("#4d443a")
const DIMMED := Color(0.5, 0.48, 0.5, 0.8)
const GLOW_IDLE := 0.28
const GLOW_HOVER := 0.4
const GLOW_SELECTED := 0.75
## Mặt bệ nằm ở độ cao này trong thẻ; món đang chọn được nhấc lên một chút.
const PEDESTAL_TOP := 152.0
const SELECTED_LIFT := 6.0
## Chân hình nằm ở 240/256 chiều cao ảnh khi không đọc được ảnh.
const DEFAULT_FOOT := 240.0 / 256.0

@export var tag_normal: StyleBox
@export var tag_selected: StyleBox
@export var tag_locked: StyleBox
@export var tag_sold_out: StyleBox

@onready var glow: TextureRect = $Glow
@onready var pedestal: TextureRect = $Pedestal
@onready var icon_rect: TextureRect = $Icon
@onready var ribbon: Control = $Ribbon
@onready var lock_badge: Control = $LockBadge
@onready var lock_label: Label = $LockBadge/Row/Label
@onready var owned_badge: Control = $OwnedBadge
@onready var stock_badge: Control = $StockBadge
@onready var stock_label: Label = $StockBadge/Label
@onready var tag: PanelContainer = $Tag
@onready var name_label: Label = $Tag/VBox/Name
@onready var gold_icon: TextureRect = $Tag/VBox/PriceRow/GoldIcon
@onready var price_label: Label = $Tag/VBox/PriceRow/Price
@onready var focus_ring: Panel = $FocusRing

## Chân hình của từng icon (tỉ lệ theo chiều cao), chỉ đo một lần.
static var _foot_cache := {}

var entry_data: Dictionary = {}
var _selected := false


func _ready() -> void:
	pressed.connect(_emit_selected)
	focus_entered.connect(_on_focus_entered)
	focus_exited.connect(focus_ring.hide)
	mouse_entered.connect(_refresh_look)
	mouse_exited.connect(_refresh_look)
	tag.minimum_size_changed.connect(tag.reset_size, CONNECT_DEFERRED)    # tên ngắn lại thì thẻ thấp lại
	tag.resized.connect(func() -> void: focus_ring.size = tag.size)
	if not entry_data.is_empty():
		_apply()


func setup(p_entry: Dictionary, selected: bool) -> void:
	entry_data = p_entry
	_selected = selected
	if is_node_ready():
		_apply()


func set_selected(on: bool) -> void:
	_selected = on
	_refresh_look()


func is_sold_out() -> bool:
	return bool(entry_data.get("sold_out", false))


func _apply() -> void:
	var is_eq := bool(entry_data.get("is_equipment", false))
	var sold_out := is_sold_out()
	var lacking := not sold_out and not bool(entry_data.get("can_afford", true))

	disabled = sold_out
	focus_mode = Control.FOCUS_NONE if sold_out else Control.FOCUS_ALL
	mouse_default_cursor_shape = Control.CURSOR_ARROW if sold_out else Control.CURSOR_POINTING_HAND

	icon_rect.texture = _icon_texture(is_eq)
	name_label.text = String(entry_data.get("name", ""))
	name_label.add_theme_color_override("font_color", NAME_SOLD_OUT if sold_out else _rarity()[0])
	price_label.text = TWFUI.fmt_int(int(entry_data.get("price", 0)))
	price_label.add_theme_color_override("font_color", PRICE_LACKING if lacking else PRICE_COLOR)

	ribbon.visible = sold_out
	owned_badge.visible = sold_out and is_eq and bool(entry_data.get("owned", false))
	lock_badge.visible = not sold_out and _is_level_locked()
	lock_label.text = "Cấp %d" % int(entry_data.get("req_level", 1))
	stock_badge.visible = not sold_out and int(entry_data.get("max_stock", -1)) > 1
	stock_label.text = "×%d" % int(entry_data.get("remaining_stock", 0))
	_refresh_look()


func _refresh_look() -> void:
	var sold_out := is_sold_out()
	var dim := DIMMED if sold_out else Color.WHITE
	icon_rect.modulate = dim
	pedestal.modulate = dim
	gold_icon.modulate = dim
	glow.visible = not sold_out
	glow.modulate = Color(_rarity()[1], GLOW_SELECTED if _selected else (GLOW_HOVER if is_hovered() else GLOW_IDLE))
	icon_rect.position.y = PEDESTAL_TOP - icon_rect.size.y * _foot_of(icon_rect.texture) - (SELECTED_LIFT if _selected else 0.0)
	var style := tag_normal
	if sold_out:
		style = tag_sold_out
	elif _selected:
		style = tag_selected
	elif _is_level_locked():
		style = tag_locked
	tag.add_theme_stylebox_override("panel", style)


func _rarity() -> Array:
	return RARITY_COLOR.get(String(entry_data.get("rarity", "common")), RARITY_COLOR["common"])


func _is_level_locked() -> bool:
	return not bool(entry_data.get("level_ok", true))


func _icon_texture(is_eq: bool) -> Texture2D:
	var tex := entry_data.get("icon") as Texture2D
	if tex:
		return tex
	if is_eq:
		return load(TWFItemSlot.DIR + "03_IconTrangBi/Icon_Item_%s.png" % TWFItemSlot.SLOT_FILE.get(entry_data.get("slot", "head"), "Mu"))
	return load("res://assets/ui/Man_00_SoPhuThuy_Chung/BK_Icon_Bag.png")


## Đáy phần có hình của icon, để món đứng đúng trên mặt bệ dù ảnh chừa lề khác nhau.
static func _foot_of(tex: Texture2D) -> float:
	if tex == null:
		return DEFAULT_FOOT
	if not _foot_cache.has(tex):
		var img := tex.get_image()
		var used := img.get_used_rect() if img else Rect2i()
		_foot_cache[tex] = float(used.end.y) / img.get_height() if used.has_area() else DEFAULT_FOOT
	return _foot_cache[tex]


func _on_focus_entered() -> void:
	focus_ring.visible = has_focus(true)
	_emit_selected()


func _emit_selected() -> void:
	var id := String(entry_data.get("id", ""))
	if id != "":
		item_selected.emit(id)
