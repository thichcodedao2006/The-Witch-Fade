## Ô phần thưởng (giấy nhạt + icon + chữ).
extends PanelContainer
class_name TWFRewardChip

const ICON := {
	"xp": preload("res://assets/ui/Man_02_SoNhiemVu/QJ_Icon_XP.png"),
	"gold": preload("res://assets/ui/Man_02_SoNhiemVu/QJ_Icon_Gold.png"),
	"item": preload("res://assets/ui/Man_02_SoNhiemVu/QJ_Icon_Item.png"),
	"pact": preload("res://assets/ui/Man_02_SoNhiemVu/QJ_Icon_Item.png"),
}
@onready var icon: TextureRect = $Row/Icon
@onready var label: Label = $Row/Label

func setup(kind: String, t: String, received := false) -> void:
	icon.texture = ICON.get(kind, ICON["item"])
	label.text = t
	modulate = Color(1, 1, 1, 0.6) if received else Color.WHITE
