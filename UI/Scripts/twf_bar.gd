## Thanh chỉ số có thanh trễ (máu tụt chậm phía sau). Chứa 2 TextureProgressBar con: "Lag" (tuỳ chọn) và "Fill".
extends Control
class_name TWFBar

@export var lag_delay := 0.35
@export var lag_speed := 0.45
@onready var _fill: TextureProgressBar = $Fill
@onready var _lag: TextureProgressBar = get_node_or_null("Lag")
var _tw: Tween

func set_value(cur: float, max_value: float) -> void:
	_fill.max_value = max_value
	var old := _fill.value
	_fill.value = cur
	if _lag == null:
		return
	_lag.max_value = max_value
	if cur >= old:
		_lag.value = cur
		return
	if _tw: _tw.kill()
	_tw = create_tween()
	_tw.tween_interval(lag_delay)
	_tw.tween_property(_lag, "value", cur, lag_speed).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
