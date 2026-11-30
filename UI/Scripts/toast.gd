## Một thông báo vật phẩm (góc phải dưới). kind: "normal" | "pact" (viền máu) | "green"
extends PanelContainer
class_name TWFToast

@export var style_normal: StyleBox
@export var style_pact: StyleBox
@export var lifetime := 3.5
@onready var icon: TextureRect = $Row/IconFrame/Icon
@onready var title: Label = $Row/Text/Title
@onready var sub: Label = $Row/Text/Sub

func setup(icon_tex: Texture2D, text: String, sub_text := "", kind := "normal") -> void:
	icon.texture = icon_tex
	title.text = text
	sub.text = sub_text
	sub.visible = sub_text != ""
	if kind == "pact" and style_pact:
		add_theme_stylebox_override("panel", style_pact)
		title.add_theme_color_override("font_color", Color("#E89A86"))
	elif kind == "green":
		title.add_theme_color_override("font_color", Color("#A9C98A"))
	modulate.a = 0.0
	var tw := create_tween()
	tw.tween_property(self, "modulate:a", 1.0, 0.2)
	if lifetime > 0.0:
		tw.tween_interval(lifetime)
		tw.tween_property(self, "modulate:a", 0.0, 0.5)
		tw.tween_callback(queue_free)
