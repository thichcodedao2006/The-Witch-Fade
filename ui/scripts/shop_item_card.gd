## Một thẻ mặt hàng trong lưới cửa hàng (icon TWFItemSlot + tên + giá + trạng thái).
extends Button
class_name TWFShopItemCard

signal item_selected(item_id: String)

const INK := Color("#1a120e")
const INK_MUTED := Color("#5b4c3d")
const UP := Color("#24491b")
const DOWN := Color("#8b1e16")
const GOLD_COL := Color("#7a4b0b")
const RARITY_COLOR := {
	"common": Color("#4a4540"),
	"rare": Color("#24466c"),
	"epic": Color("#4a2e75"),
	"legendary": Color("#6e450a"),
}

@onready var slot_view: TWFItemSlot = $Margin/Row/Slot
@onready var name_label: Label = $Margin/Row/Info/Name
@onready var meta_label: Label = $Margin/Row/Info/Meta
@onready var price_label: Label = $Margin/Row/Info/Bottom/Price
@onready var status_label: Label = $Margin/Row/Info/Bottom/Status

var entry_data: Dictionary = {}


func _ready() -> void:
	toggle_mode = true
	pressed.connect(_on_pressed)
	if not entry_data.is_empty():
		_apply()


func setup(p_entry: Dictionary, selected: bool) -> void:
	entry_data = p_entry
	set_pressed_no_signal(selected)
	if is_node_ready():
		_apply()


func _apply() -> void:
	if entry_data.is_empty():
		return
	slot_view.setup(entry_data)
	name_label.text = String(entry_data.get("name", ""))
	if entry_data.get("is_equipment", false):
		var rk := String(entry_data.get("rarity", "common"))
		name_label.add_theme_color_override("font_color", RARITY_COLOR.get(rk, INK))
		meta_label.text = "%s · Cấp %d" % [
			String(entry_data.get("slot_name", "")),
			int(entry_data.get("req_level", 1)),
		]
	else:
		name_label.add_theme_color_override("font_color", INK)
		meta_label.text = String(entry_data.get("category_name", "Vật phẩm"))

	var price: int = int(entry_data.get("price", 0))
	price_label.text = TWFUI.fmt_int(price)
	var can_afford: bool = bool(entry_data.get("can_afford", true))
	var sold_out: bool = bool(entry_data.get("sold_out", false))
	var level_ok: bool = bool(entry_data.get("level_ok", true))
	var owned: bool = bool(entry_data.get("owned", false))
	var remaining: int = int(entry_data.get("remaining_stock", -1))

	var is_eq: bool = bool(entry_data.get("is_equipment", false))
	if sold_out:
		status_label.text = "Đã sở hữu" if (owned and is_eq) else "Hết hàng"
		status_label.add_theme_color_override("font_color", UP if (owned and is_eq) else INK_MUTED)
		status_label.visible = true
		price_label.add_theme_color_override("font_color", INK_MUTED)
		modulate = Color(0.84, 0.82, 0.78, 0.92)
	elif not level_ok:
		status_label.text = "Cần cấp %d" % int(entry_data.get("req_level", 1))
		status_label.add_theme_color_override("font_color", DOWN)
		status_label.visible = true
		price_label.add_theme_color_override("font_color", GOLD_COL if can_afford else DOWN)
		modulate = Color(0.92, 0.88, 0.85, 0.96)
	elif not can_afford:
		status_label.text = "Thiếu vàng"
		status_label.add_theme_color_override("font_color", DOWN)
		status_label.visible = true
		price_label.add_theme_color_override("font_color", DOWN)
		modulate = Color.WHITE
	else:
		if remaining > 0:
			status_label.text = "Còn %d" % remaining
			status_label.add_theme_color_override("font_color", INK_MUTED)
			status_label.visible = true
		else:
			status_label.visible = false
		price_label.add_theme_color_override("font_color", GOLD_COL)
		modulate = Color.WHITE


func _on_pressed() -> void:
	var id := String(entry_data.get("id", ""))
	if id != "":
		item_selected.emit(id)
