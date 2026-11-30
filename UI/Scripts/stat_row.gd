## Một dòng chỉ số: icon, tên, giá trị, mức thay đổi khi xem trước trang bị, thanh tỉ lệ.
extends Control
class_name TWFStatRow

const UP := Color("#24491b")
const DOWN := Color("#74150f")

@export var stat_key := "hp"
@export var icon: Texture2D
@export var fill_texture: Texture2D
@export var stat_name := "Máu":
	set(v):
		stat_name = v
		if is_node_ready(): $Name.text = v

@onready var value_label: Label = $Value
@onready var delta_label: Label = $Delta
@onready var arrow_up: Control = $ArrowUp
@onready var arrow_down: Control = $ArrowDown
@onready var fill: TextureProgressBar = $Fill
@onready var preview_up: TextureRect = $PreviewUp
@onready var preview_down: TextureRect = $PreviewDown

var _frac := 0.0

func _ready() -> void:
	$Name.text = stat_name
	if icon: $Icon.texture = icon
	if fill_texture: fill.texture_progress = fill_texture
	clear_preview()

## value_text: chữ hiện ("240", "5%", "—"); frac: 0..1 độ dài thanh.
func set_value(value_text: String, frac: float) -> void:
	value_label.text = value_text
	_frac = clampf(frac, 0.0, 1.0)
	fill.value = _frac * 100.0

## Xem trước: delta_text ("+30"), dfrac: phần thanh thay đổi (âm = giảm).
func set_preview(delta_text: String, dfrac: float) -> void:
	if delta_text == "":
		clear_preview()
		return
	var up := dfrac >= 0.0
	delta_label.text = delta_text
	delta_label.add_theme_color_override("font_color", UP if up else DOWN)
	delta_label.visible = true
	arrow_up.visible = up
	arrow_down.visible = not up
	var w := fill.size.x
	if up:
		preview_up.visible = true
		preview_down.visible = false
		preview_up.position.x = fill.position.x + w * _frac
		preview_up.size.x = w * minf(dfrac, 1.0 - _frac)
	else:
		preview_down.visible = true
		preview_up.visible = false
		var d := minf(-dfrac, _frac)
		preview_down.position.x = fill.position.x + w * (_frac - d)
		preview_down.size.x = w * d
	value_label.offset_right = -72

func clear_preview() -> void:
	delta_label.visible = false
	arrow_up.visible = false
	arrow_down.visible = false
	preview_up.visible = false
	preview_down.visible = false
	value_label.offset_right = 0
