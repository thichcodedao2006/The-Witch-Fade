extends Control
const CHECK := preload("res://assets/ui/03_Icons/PNG_72px/Icon_Xong.png")
@onready var bullet: TextureRect = $Row/Bullet
@onready var label: Label = $Row/Text
@onready var tag: Control = $Row/Tag
@onready var progress: Label = $Row/Progress
@onready var hl: NinePatchRect = $Highlight

func setup(text: String, prog: String, done: bool, pre: bool, highlight: bool) -> void:
	label.text = text
	progress.text = prog
	tag.visible = pre
	hl.visible = highlight
	if done:
		bullet.texture = CHECK
		bullet.modulate = Color("#8ECA3C")
		label.modulate = Color("#B4AA92")
