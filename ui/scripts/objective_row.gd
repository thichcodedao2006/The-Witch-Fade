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
		var tw := text_label.get_theme_font("font").get_string_size(text_label.text, HORIZONTAL_ALIGNMENT_LEFT, -1,
			text_label.get_theme_font_size("font_size")).x + 6
		strike.size.x = minf(tw, text_label.size.x + 2)   # không dài quá vùng chữ
		strike.position.y = text_label.position.y + _line_h * 0.5 - strike.size.y * 0.5

const ROW_H := 42.0          # chiều cao 1 dòng; ô tick nằm giữa hàng đầu này
var _line_h := 0.0

## Chữ dài thì xuống dòng và dòng cao thêm (trước đây bị cắt "…").
## Không có tiến độ / nhãn bên phải thì chữ được dùng cả bề ngang. Trả về true nếu nhiều dòng.
## Chữ canh TRÊN: dòng đầu luôn ngang ô tick / gạch ngang; dòng sau (nếu có) kéo dài xuống.
## Số dòng lấy từ chính Label sau khi đặt bề ngang, nên khớp với lúc vẽ (trước đây đo riêng bằng
## font nên có lúc ra 2 dòng trong khi chữ chỉ 1 dòng → dòng cao lên, chữ canh giữa bị tụt xuống).
func _layout_text(has_right: bool) -> bool:
	text_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text_label.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING
	text_label.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	var w := (progress.position.x - 8.0 if has_right else size.x - 6.0) - text_label.position.x
	var fs := text_label.get_theme_font_size("font_size")
	_line_h = text_label.get_theme_font("font").get_height(fs)
	var spacing := float(text_label.get_theme_constant("line_spacing"))
	text_label.size = Vector2(w, ROW_H)
	var lines := maxi(text_label.get_line_count(), 1)
	var top := floorf((ROW_H - _line_h) * 0.5)
	var text_h := lines * _line_h + (lines - 1) * spacing
	var row_h := maxf(ROW_H, ceilf(top + text_h + (ROW_H - top - _line_h)))
	text_label.position.y = top
	text_label.size = Vector2(w, row_h - top)
	custom_minimum_size.y = row_h
	size.y = row_h
	return lines > 1
