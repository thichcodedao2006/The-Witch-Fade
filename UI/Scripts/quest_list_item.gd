extends Button
class_name TWFQuestListItem

@export var style_warning: StyleBox
@export var style_done: StyleBox
@onready var title: Label = $Box/Title
@onready var sub: Label = $Box/Sub
@onready var pin: TextureRect = $Pin
var quest_id := ""
const STATE_COLOR := {"active": "#EBC27A", "new": "#B4AA92", "alt": "#E0A07A", "done": "#857A64"}

func setup(q: Dictionary, type_text: String) -> void:
	quest_id = q.id
	title.text = q.name
	sub.text = "%s · %s" % [type_text, q.get("state_text", "")]
	sub.add_theme_color_override("font_color", Color(STATE_COLOR.get(q.state, "#B4AA92")))
	set_tracked(q.get("tracked", false))
	if q.state == "alt" and style_warning:
		add_theme_stylebox_override("normal", style_warning)
	if q.state == "done" and style_done:
		add_theme_stylebox_override("normal", style_done)
		modulate.a = 0.75

func set_tracked(on: bool) -> void:
	pin.visible = on

func set_selected(on: bool) -> void:
	button_pressed = on
