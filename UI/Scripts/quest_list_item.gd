## Một dòng nhiệm vụ trong cột trái của Sổ nhiệm vụ.
extends Button
class_name TWFQuestListItem

const ICON_MAIN := preload("res://assets/ui/Man_02_SoNhiemVu/QJ_Icon_Main.png")
const ICON_SIDE := preload("res://assets/ui/Man_02_SoNhiemVu/QJ_Icon_Side.png")
const INK := Color("#1a120e")
const INK2 := Color("#3a2a1c")
const FADE := Color("#6a5a48")
const BLOOD := Color("#8e1f22")

@onready var icon_rect: TextureRect = $Icon
@onready var title: Label = $Title
@onready var strike: Control = $Strike
@onready var sub: Label = $Sub
@onready var state_label: Label = $State
@onready var tag_new: Control = $TagNew
@onready var tracked_box: Control = $Tracked
@onready var divider: Control = $Divider
var quest_id := ""

func setup(q: Dictionary, type_text: String) -> void:
	quest_id = q.id
	var st: String = q.get("state", "active")
	var done := st == "done"
	icon_rect.texture = ICON_MAIN if q.get("type", "") == "main" else ICON_SIDE
	title.text = q.name
	title.add_theme_color_override("font_color", FADE if done else INK)
	sub.text = "Nhiệm vụ %s" % type_text.to_lower()
	sub.add_theme_color_override("font_color", FADE if done else INK2)
	strike.visible = done
	if done:
		strike.size.x = title.get_theme_font("font").get_string_size(title.text, HORIZONTAL_ALIGNMENT_LEFT, -1,
			title.get_theme_font_size("font_size")).x + 6
	tag_new.visible = st == "new"
	state_label.visible = st != "new"
	state_label.text = q.get("state_text", "")
	state_label.add_theme_color_override("font_color", BLOOD if st == "ready" or st == "alt" else (FADE if done else INK2))
	set_tracked(q.get("tracked", false))

func set_tracked(on: bool) -> void:
	tracked_box.visible = on

func set_selected(on: bool) -> void:
	button_pressed = on
	divider.visible = not on
