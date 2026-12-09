class_name Letterbox
extends CanvasLayer

## Hai dải đen trên / dưới kiểu màn ảnh rộng.
## Layer 20: trên HUD, dưới hộp thoại (30) và lớp fade (100).

var _top: ColorRect
var _bottom: ColorRect
var _amount := 0.0
var _ratio := 0.12
var _tween: Tween

func _ready() -> void:
	layer = 20
	process_mode = Node.PROCESS_MODE_ALWAYS
	_top = _make_bar(Control.PRESET_TOP_WIDE)
	_bottom = _make_bar(Control.PRESET_BOTTOM_WIDE)
	_apply(0.0)

func _make_bar(preset: Control.LayoutPreset) -> ColorRect:
	var r := ColorRect.new()
	r.color = Color.BLACK
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(r)
	r.set_anchors_and_offsets_preset(preset)
	return r

func show_bars(ratio := 0.12, duration := 0.6) -> void:
	_ratio = clampf(ratio, 0.0, 0.5)
	await _tween_to(1.0, duration)

func hide_bars(duration := 0.6) -> void:
	await _tween_to(0.0, duration)

func _tween_to(target: float, duration: float) -> void:
	if _tween and _tween.is_valid():
		_tween.kill()
	if duration <= 0.0:
		_apply(target)
		return
	var ease_type := Tween.EASE_OUT if target > _amount else Tween.EASE_IN
	_tween = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(ease_type)
	_tween.tween_method(_apply, _amount, target, duration)
	await _tween.finished

func _apply(t: float) -> void:
	_amount = t
	var h := _ratio * t
	_top.set_anchor_and_offset(SIDE_BOTTOM, h, 0.0)
	_bottom.set_anchor_and_offset(SIDE_TOP, 1.0 - h, 0.0)
