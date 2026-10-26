# res://ui/damage_numbers/damage_number.gd
extends Label3D

signal finished(number: Label3D)

const RISE := 0.8
const DURATION := 0.6

var _tween: Tween
var _default_outline: Color

func _ready() -> void:
	_default_outline = outline_modulate
	visible = false

func show_number(amount: float, color: Color, is_reaction: bool, pos: Vector3) -> void:
	if _tween and _tween.is_valid():
		_tween.kill()

	text = str(roundi(amount))
	modulate = color
	outline_modulate = _default_outline
	if is_reaction:
		text = "Bùng Cháy!\n" + text
		outline_modulate = Color(0.25, 0.35, 0.15)

	global_position = pos
	visible = true

	_tween = create_tween().set_parallel()
	_tween.tween_property(self, "global_position:y", pos.y + RISE, DURATION) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_tween.tween_property(self, "modulate:a", 0.0, DURATION).set_delay(0.25)
	_tween.chain().tween_callback(_on_done)

func _on_done() -> void:
	visible = false
	finished.emit(self)
