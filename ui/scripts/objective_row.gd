## Một dòng mục tiêu trong trang chi tiết nhiệm vụ.
extends Control
class_name TWFObjectiveRow

const ICON := {
	"todo": preload("res://assets/ui/Man_00_SoPhuThuy_Chung/BK_Checkbox_Empty.png"),
	"done": preload("res://assets/ui/Man_00_SoPhuThuy_Chung/BK_Checkbox_Done.png"),
	"fail": preload("res://assets/ui/Man_00_SoPhuThuy_Chung/BK_Checkbox_Fail.png"),
}
const COLOR := {"todo": "#1a120e", "done": "#6a5a48", "fail": "#5e1a12"}
@onready var icon: TextureRect = $Icon
@onready var text_label: Label = $Text
@onready var strike: Control = $Strike
@onready var tag: Control = $Tag
@onready var progress: Label = $Progress

## o: {text, state ("todo"|"done"|"fail"), progress, pre}
func setup(o: Dictionary) -> void:
	var st: String = o.get("state", "todo")
	icon.texture = ICON.get(st, ICON["todo"])
	text_label.text = o.get("text", "")
	text_label.add_theme_color_override("font_color", Color(COLOR.get(st, "#1a120e")))
	tag.visible = o.get("pre", false)
	if st == "fail":
		progress.text = "Thất bại"
		progress.add_theme_color_override("font_color", Color("#8e1f22"))
		progress.theme_type_variation = &"InkItalic"
	else:
		progress.text = o.get("progress", "")
	var multi := _layout_text(progress.text != "" or tag.visible)
	strike.visible = st == "done" and not multi     # nhiều dòng: chỉ làm mờ + dấu tích, không gạch
	if strike.visible:
		strike.size.x = text_label.get_theme_font("font").get_string_size(text_label.text, HORIZONTAL_ALIGNMENT_LEFT, -1,
			text_label.get_theme_font_size("font_size")).x + 6

## Chữ dài thì xuống dòng và dòng cao thêm (trước đây bị cắt "…").
## Không có tiến độ / nhãn bên phải thì chữ được dùng cả bề ngang. Trả về true nếu nhiều dòng.
func _layout_text(has_right: bool) -> bool:
	text_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text_label.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING
	var w := (progress.position.x - 8.0 if has_right else size.x - 6.0) - text_label.position.x
	var font := text_label.get_theme_font("font")
	var fs := text_label.get_theme_font_size("font_size")
	var h := font.get_multiline_string_size(text_label.text, HORIZONTAL_ALIGNMENT_LEFT, w, fs).y
	var row_h := maxf(42.0, ceilf(h) + 8.0)
	text_label.size = Vector2(w, row_h)
	custom_minimum_size.y = row_h
	size.y = row_h
	return h > font.get_height(fs) * 1.5
