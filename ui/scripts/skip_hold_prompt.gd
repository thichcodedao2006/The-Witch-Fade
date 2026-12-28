## Lời nhắc "Giữ để bỏ qua" ở góc phải dưới: chữ + vòng tròn có phím "ESC" ở giữa, vòng sáng dần theo thời gian giữ.
## Giữ phím đủ hold_time giây → phát skipped (một lần). Thả phím trước khi đầy thì vòng tụt dần về 0.
## Tự dựng giao diện bằng code, chạy cả khi game pause.
## Dùng: var p := SkipHoldPrompt.new(); p.skipped.connect(...); add_child(p)  — xong thì queue_free().
class_name SkipHoldPrompt
extends CanvasLayer
const _FONT_BOLD := preload("res://ui/theme/font_body_fira_700.tres")

signal skipped

const THEME_PATH := "res://ui/theme/twf_theme.tres"
const GOLD := Color("#FFE7B0")

@export var action := &"ui_cancel"
@export var hold_time := 1.0
@export var text := "Giữ để bỏ qua"
## Chữ trong vòng tròn (tên phím).
@export var key_text := "ESC"
## Độ mờ của lời nhắc khi không giữ phím (0 = ẩn hẳn).
@export_range(0.0, 1.0) var idle_alpha := 0.4
## Lúc mới hiện: hiện rõ trong chừng ấy giây rồi mờ dần về idle_alpha.
@export var hint_time := 3.0

var _held := 0.0
var _bright := 0.0          # còn bao lâu thì hết hiện rõ
var _armed := false         # phím đang giữ từ trước khi lời nhắc hiện thì phải thả ra một lần
var _done := false
var _screen: Control
var _box: Control
var _key: Label
var _finger := -1           # ngón tay đang giữ lên lời nhắc (chơi bằng cảm ứng)
var _ring: Ring

## Vòng tiến độ: nền tối + viền mờ, cung sáng chạy theo chiều kim đồng hồ từ đỉnh.
class Ring extends Control:
	var value := 0.0:
		set(v):
			if not is_equal_approx(v, value):
				value = v
				queue_redraw()
	var thickness := 6.0
	var track_color := Color(1, 1, 1, 0.22)
	var fill_color := Color("#FFE7B0")

	func _draw() -> void:
		var c := size * 0.5
		var r := minf(size.x, size.y) * 0.5 - thickness * 0.5
		draw_circle(c, r, Color(0, 0, 0, 0.45))
		draw_arc(c, r, 0.0, TAU, 64, track_color, thickness, true)
		if value > 0.0:
			var start := -PI * 0.5
			draw_arc(c, r, start, start + TAU * value, maxi(8, int(64.0 * value)), fill_color, thickness, true)

func _init() -> void:
	layer = 120                                  # trên video (110) và màn đen GameManager (100)
	process_mode = Node.PROCESS_MODE_ALWAYS

func _ready() -> void:
	_build()
	_bright = hint_time
	_armed = not Input.is_action_pressed(action)
	get_viewport().size_changed.connect(_fit)

func _process(dt: float) -> void:
	if _done:
		return
	var pressed := Input.is_action_pressed(action) or _finger != -1
	if not _armed:
		_armed = not pressed
		pressed = false
	if pressed:
		_held += dt
		_bright = 1.5
	else:
		_held = maxf(0.0, _held - dt * 2.0)
		_bright = maxf(0.0, _bright - dt)
	var k := clampf(_held / hold_time, 0.0, 1.0)
	_ring.value = k
	var target := 1.0 if (_bright > 0.0 or _held > 0.0) else idle_alpha
	_box.modulate.a = move_toward(_box.modulate.a, target, dt * 3.0)
	if k >= 1.0:
		_done = true
		_pop()
		skipped.emit()

## Cảm ứng: chạm giữ ngay lên lời nhắc thay cho phím.
func _input(event: InputEvent) -> void:
	TWFTouch.observe(event)
	var touch := event as InputEventScreenTouch
	if touch == null:
		return
	if not touch.pressed:
		if touch.index == _finger:
			_finger = -1
	elif _finger == -1 and _touch_area().has_point(touch.position):
		_finger = touch.index
		_armed = true
		get_viewport().set_input_as_handled()

func _touch_area() -> Rect2:
	return (_box.get_global_transform_with_canvas() * Rect2(Vector2.ZERO, _box.size)).grow(8.0)

## Chữ trong vòng: tên phím, hoặc mũi tên tua khi chơi bằng cảm ứng.
func _refresh_key() -> void:
	_key.text = "»" if TWFTouch.is_active() else key_text

## Đầy vòng: nảy nhẹ cho người chơi biết đã nhận lệnh.
func _pop() -> void:
	_ring.pivot_offset = _ring.size * 0.5
	var tw := _ring.create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(_ring, "scale", Vector2.ONE * 1.15, 0.08)
	tw.tween_property(_ring, "scale", Vector2.ONE, 0.12)

# ------------------------------------------------------------ giao diện
func _build() -> void:
	_screen = Control.new()
	_screen.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if ResourceLoader.exists(THEME_PATH):
		_screen.theme = load(THEME_PATH)
	add_child(_screen)

	var box := HBoxContainer.new()
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.alignment = BoxContainer.ALIGNMENT_END
	box.add_theme_constant_override("separation", 16)
	box.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	box.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	box.grow_vertical = Control.GROW_DIRECTION_BEGIN
	box.offset_left = -560.0
	box.offset_top = -136.0
	box.offset_right = -56.0
	box.offset_bottom = -48.0
	box.modulate.a = 0.0
	_screen.add_child(box)
	_box = box

	var label := Label.new()
	label.text = text
	label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	label.add_theme_font_size_override("font_size", 29)
	label.add_theme_color_override("font_color", GOLD)
	label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	label.add_theme_constant_override("outline_size", 8)
	box.add_child(label)

	_ring = Ring.new()
	_ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ring.custom_minimum_size = Vector2(80, 80)
	_ring.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	box.add_child(_ring)

	var key := Label.new()
	_key = key
	_refresh_key()
	TWFSettings.add_keybind_listener(_refresh_key)
	key.set_anchors_preset(Control.PRESET_FULL_RECT)
	key.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	key.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	key.add_theme_font_size_override("font_size", 22)
	key.add_theme_font_override("font", _FONT_BOLD)
	key.add_theme_color_override("font_color", GOLD)
	key.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	key.add_theme_constant_override("outline_size", 6)
	_ring.add_child(key)
	_fit()

## Khung thiết kế 1920×1080 thu về đúng cửa sổ, giống các UI khác (TWFUI).
func _fit() -> void:
	if _screen:
		TWFUI.fit_control(_screen, TWFUI.screen_size(self))
