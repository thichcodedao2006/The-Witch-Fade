## Một dòng mục tiêu trên tờ theo dõi nhiệm vụ.
extends Control
class_name TWFTrackerRow

const BULLET := preload("res://assets/ui/Man_01_HUD/04_TheoDoiNhiemVu/QT_Bullet.png")
const BULLET_ACTIVE := preload("res://assets/ui/Man_01_HUD/04_TheoDoiNhiemVu/QT_Bullet_Active.png")
const DONE_COLOR := Color("#6a5642")

@onready var bullet: TextureRect = $Bullet
@onready var check: TextureRect = $Check
@onready var label: Label = $Text
@onready var strike: Control = $Strike
@onready var tag: Control = $Tag
@onready var progress: Label = $Progress
@onready var hl: Control = $Highlight

func setup(text: String, prog: String, done: bool, pre: bool, highlight: bool) -> void:
	label.text = text
	progress.text = prog
	tag.visible = pre
	hl.visible = highlight
	bullet.texture = BULLET_ACTIVE if highlight else BULLET
	bullet.visible = not done
	check.visible = done
	strike.visible = done
	if done:
		label.add_theme_color_override("font_color", DONE_COLOR)
		# gạch ngang đúng bằng độ dài chữ
		strike.size.x = label.get_theme_font("font").get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1,
			label.get_theme_font_size("font_size")).x + 4
