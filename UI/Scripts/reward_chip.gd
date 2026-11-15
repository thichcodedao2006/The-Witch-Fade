extends PanelContainer
const TEX := {
	"xp": preload("res://assets/ui/02_Quest/03_ChiTiet/Quest_Chip_XP.png"),
	"gold": preload("res://assets/ui/02_Quest/03_ChiTiet/Quest_Chip_Gold.png"),
	"pact": preload("res://assets/ui/02_Quest/03_ChiTiet/Quest_Chip_Pact.png"),
	"item": preload("res://assets/ui/02_Quest/03_ChiTiet/Quest_Chip_Item.png"),
}
const COLOR := {"xp": "#E3C25C", "gold": "#EBC27A", "pact": "#F0A6BF", "item": "#E4D6A9"}
@onready var label: Label = $Label

func setup(kind: String, t: String) -> void:
	var sb := StyleBoxTexture.new()
	sb.texture = TEX[kind]
	sb.texture_margin_left = 26
	sb.texture_margin_right = 12
	sb.texture_margin_top = 10
	sb.texture_margin_bottom = 10
	sb.content_margin_left = 29
	sb.content_margin_right = 13
	sb.content_margin_top = 5
	sb.content_margin_bottom = 5
	add_theme_stylebox_override("panel", sb)
	label.text = t
	label.add_theme_color_override("font_color", Color(COLOR[kind]))
