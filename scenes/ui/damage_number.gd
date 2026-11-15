# res://assets/ui/damage_numbers/damage_number.gd
extends Label3D

signal finished(number: Label3D)

const DURATION := 0.7
const PEAK := 0.6               # độ cao đỉnh vòng cung (mét)
const SIDE_DISTANCE := 0.6      # bay ngang bao xa (mét)
const END_RISE := 0.2           # điểm kết thúc cao hơn điểm xuất phát một chút

var _tween: Tween
var _default_outline: Color
var _start: Vector3
var _side: Vector3

func _ready() -> void:
	_default_outline = outline_modulate
	visible = false

## side: hướng bay ngang (đã có độ dài), vd. sang phải màn hình nhân 0.6–1.
func show_number(amount: float, color: Color, is_reaction: bool,
		pos: Vector3, side: Vector3) -> void:
	if _tween and _tween.is_valid():
		_tween.kill()

	text = str(roundi(amount))
	modulate = color
	outline_modulate = _default_outline
	if is_reaction:
		text = "Bùng Cháy!\n" + text
		outline_modulate = Color(0.25, 0.35, 0.15)

	_start = pos
	_side = side
	global_position = pos
	scale = Vector3.ONE * 0.6
	visible = true

	_tween = create_tween().set_parallel()
	# Bay theo vòng cung
	_tween.tween_method(_move, 0.0, 1.0, DURATION)
	# Bật to rồi thu về kích thước thường
	_tween.tween_property(self, "scale", Vector3.ONE * 1.3, 0.08) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_tween.tween_property(self, "scale", Vector3.ONE, 0.12).set_delay(0.08)
	# Mờ dần ở 40% thời gian cuối
	_tween.tween_property(self, "modulate:a", 0.0, DURATION * 0.4).set_delay(DURATION * 0.6)
	_tween.chain().tween_callback(_on_done)

## t chạy từ 0 tới 1. Ngang: đều theo t. Dọc: parabol, đỉnh ở giữa.
func _move(t: float) -> void:
	var arc := PEAK * 4.0 * t * (1.0 - t)
	global_position = _start + _side * SIDE_DISTANCE * t + Vector3.UP * (arc + END_RISE * t)

func _on_done() -> void:
	visible = false
	finished.emit(self)
