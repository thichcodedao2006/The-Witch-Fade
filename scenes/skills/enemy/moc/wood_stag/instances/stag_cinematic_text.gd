class_name StagCinematicText
extends CanvasLayer

## Màn chữ của cảnh chuyển GĐ3 (Mộc Hươu): panel đen phủ kín màn hình + một dòng chữ ở giữa.
## Không gõ chữ: show_card() hiện panel cùng chữ luôn; shout = true thì chữ to và rung lắc.
## Dải đen điện ảnh trên / dưới dùng Letterbox có sẵn của CutsceneDirector, không nằm ở đây.
## Tạo bằng StagCinematicText.create(parent); finish() tắt rồi tự hủy.

## Chiều cao chữ theo chiều cao màn hình (0.045 = 4,5%).
@export var say_height_ratio := 0.045
@export var shout_height_ratio := 0.075
@export var say_color := Color(0.92, 0.88, 1.0)
@export var shout_color := Color(1, 1, 1)
@export var outline_color := Color(0.24, 0.08, 0.44)
## Biên độ rung khi shout, tính theo chiều cao màn hình.
@export var shake_ratio := 0.006

var _root: Control
var _panel: ColorRect
var _holder: Control
var _label: Label
var _shaking := false
var _tween: Tween

static func create(parent: Node) -> StagCinematicText:
	var t := StagCinematicText.new()
	t.layer = 90            # trên HUD (0) và Letterbox (20), dưới lớp fade của GameManager (100)
	parent.add_child(t)
	return t

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_root = _full(Control.new(), self)
	_root.modulate.a = 0.0
	_panel = _full(ColorRect.new(), _root) as ColorRect
	_panel.color = Color.BLACK
	_holder = _full(Control.new(), _root)
	_label = _full(Label.new(), _holder) as Label
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_label.label_settings = LabelSettings.new()
	get_viewport().size_changed.connect(_fit)

func _full(c: Control, parent: Node) -> Control:
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(c)
	c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return c

## Hiện panel đen + chữ (không hiệu ứng gõ). fade: thời gian panel đen phủ lên.
func show_card(text: String, shout := false, fade := 0.35) -> void:
	_label.text = text
	_shaking = shout
	_style(shout)
	_fade_to(1.0, fade)

## Panel và chữ mờ đi, trả lại cảnh game.
func hide_card(fade := 0.35) -> void:
	_fade_to(0.0, fade)
	await get_tree().create_timer(maxf(fade, 0.01), true, false, true).timeout
	_shaking = false

func finish(fade := 0.3) -> void:
	_fade_to(0.0, fade)
	await get_tree().create_timer(maxf(fade, 0.01), true, false, true).timeout
	queue_free()

func _fade_to(a: float, time: float) -> void:
	if _tween and _tween.is_valid():
		_tween.kill()
	_tween = create_tween()
	_tween.tween_property(_root, "modulate:a", a, maxf(time, 0.01))

func _style(shout: bool) -> void:
	var ls := _label.label_settings
	var h := get_viewport().get_visible_rect().size.y
	ls.font_size = maxi(int(h * (shout_height_ratio if shout else say_height_ratio)), 12)
	ls.font_color = shout_color if shout else say_color
	ls.outline_size = maxi(int(ls.font_size * 0.16), 2)
	ls.outline_color = outline_color
	# chừa lề 8% hai bên để chữ xuống dòng thay vì tràn khỏi màn hình
	var w := get_viewport().get_visible_rect().size.x
	_label.offset_left = w * 0.08
	_label.offset_right = -w * 0.08

func _fit() -> void:
	if _label.text != "":
		_style(_shaking)

func _process(_delta: float) -> void:
	if not _shaking:
		if _holder.position != Vector2.ZERO:
			_holder.position = Vector2.ZERO
			_holder.rotation = 0.0
		return
	var a := get_viewport().get_visible_rect().size.y * shake_ratio
	_holder.position = Vector2(randf_range(-a, a), randf_range(-a, a))
	_holder.pivot_offset = _holder.size * 0.5
	_holder.rotation = randf_range(-0.006, 0.006)
