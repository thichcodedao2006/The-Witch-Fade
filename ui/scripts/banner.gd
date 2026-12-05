## Banner hiện rồi tự ẩn: dùng cho tên khu vực và thông báo nhiệm vụ.
extends Control
class_name TWFBanner

@export var hold_time := 2.5
@export var tex_new: Texture2D
@export var tex_update: Texture2D
@export var tex_done: Texture2D
@export var tex_pre: Texture2D
@onready var title: Label = $Title
@onready var sub: Label = $Sub
@onready var bg: TextureRect = get_node_or_null("Bg")
@onready var kind_label: Label = get_node_or_null("Kind")
const KIND_TEXT := {"new": "NHIỆM VỤ MỚI", "update": "CẬP NHẬT NHIỆM VỤ", "done": "HOÀN THÀNH", "pre": "MỤC TIÊU ĐÃ GHI NHẬN TRƯỚC"}
const KIND_COLOR := {"new": "#8E1F22", "update": "#3A2A1C", "done": "#24491B", "pre": "#24491B"}

## hold <= 0: hiện mãi (dùng khi xem thử)
func show_banner(title_text: String, sub_text := "", kind := "", hold := -1.0) -> void:
	title.text = title_text
	sub.text = sub_text
	sub.visible = sub_text != ""
	if kind != "" and bg:
		bg.texture = {"new": tex_new, "update": tex_update, "done": tex_done, "pre": tex_pre}.get(kind, tex_new)
		kind_label.text = KIND_TEXT.get(kind, "")
		kind_label.add_theme_color_override("font_color", Color(KIND_COLOR.get(kind, "#3A2A1C")))
	visible = true
	modulate.a = 0.0
	var tw := create_tween()
	tw.tween_property(self, "modulate:a", 1.0, 0.35)
	var h := hold_time if hold < 0.0 else hold
	if h > 0.0:
		tw.tween_interval(h)
		tw.tween_property(self, "modulate:a", 0.0, 0.6)
		tw.tween_callback(hide)
