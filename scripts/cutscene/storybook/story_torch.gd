class_name StoryTorch
extends Node2D

## Đuốc giấy: quầng sáng cộng màu + 3 lớp lửa hình giọt nước đung đưa, chập chờn.
@export var seed := 1.0
@export var size := 1.0

@onready var glow: Sprite2D = $Glow
@onready var flames: Array = [$Flame1, $Flame2, $Flame3]

var _t := 0.0

func _process(dt: float) -> void:
	_t += dt
	var f := 0.82 + 0.1 * sin(_t * 8.3 + seed) + 0.08 * sin(_t * 21.7 + seed * 2.1)
	glow.modulate.a = f / 0.82 * 0.9
	var ph := [0.0, 1.3, 2.1]
	var sc := [1.0, 0.72, 0.42]
	for i in 3:
		var w: float = sin(_t * 9.0 + ph[i] + seed) * 4.0
		flames[i].skew = -atan(w / (62.0 * sc[i]))
		flames[i].scale = Vector2(1.0, 0.9 + 0.1 * f)
