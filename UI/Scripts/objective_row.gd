extends VBoxContainer
const ICON := {
	"todo": preload("res://assets/ui/02_Quest/03_ChiTiet/Quest_Obj_Todo.png"),
	"done": preload("res://assets/ui/02_Quest/03_ChiTiet/Quest_Obj_Done.png"),
	"fail": preload("res://assets/ui/02_Quest/03_ChiTiet/Quest_Obj_Failed.png"),
}
@onready var icon: TextureRect = $Row/Icon
@onready var text_label: Label = $Row/Text
@onready var tag: Control = $Row/Tag
@onready var progress: Label = $Row/Progress

## o: {text, state ("todo"|"done"|"fail"), progress, pre}
func setup(o: Dictionary) -> void:
	var st: String = o.get("state", "todo")
	icon.texture = ICON[st]
	text_label.text = o.get("text", "")
	progress.text = o.get("progress", "")
	tag.visible = o.get("pre", false)
	if st == "done": text_label.add_theme_color_override("font_color", Color("#B4AA92"))
	if st == "fail": text_label.add_theme_color_override("font_color", Color("#857A64"))
