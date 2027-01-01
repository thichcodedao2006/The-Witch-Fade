## Một món trong lưới của lò rèn. Đủ nguyên liệu thì sáng, thiếu thì tối, rèn rồi thì có dấu tích.
extends Button
class_name TWFForgeCard

const DIM := Color(0.42, 0.38, 0.38)
const RARITY_GLOW := {
	"common": Color("#d9c08a"), "rare": Color("#63a8ff"), "epic": Color("#b27cff"), "legendary": Color("#ffc23c"),
}

@onready var glow: TextureRect = $Glow
@onready var icon_rect: TextureRect = $Icon
@onready var done_mark: TextureRect = $Done
@onready var frame: Panel = $Frame

var entry: Dictionary = {}


func setup(e: Dictionary) -> void:
	entry = e
	var lit: bool = e.can_craft or e.crafted
	icon_rect.texture = e.icon
	icon_rect.modulate = Color.WHITE if lit else DIM
	glow.visible = e.can_craft
	glow.modulate = Color(RARITY_GLOW[e.rarity], 0.8)
	self_modulate = Color.WHITE if lit else Color(0.72, 0.7, 0.7)
	done_mark.visible = e.crafted


func set_selected(on: bool) -> void:
	frame.visible = on
	pivot_offset = size * 0.5
	scale = Vector2.ONE * (1.06 if on else 1.0)
	z_index = 1 if on else 0
