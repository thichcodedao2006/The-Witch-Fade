## Cái cân ở sạp cá: đĩa trái là cá sắp bán, đĩa phải là tiền nhận được. Chưa cân gì thì quả cân kéo lệch một bên.
extends Control
class_name TWFFishScale

const ARM := 118.0
const TILT_EMPTY := 9.0
const TILT_TIME := 0.25
## Cứ chừng này vàng thì vẽ thêm một đồng xu.
const GOLD_PER_COIN := 22

@onready var beam: Control = $Beam
@onready var left_pan: Control = $LeftPan
@onready var right_pan: Control = $RightPan
@onready var fishes: Array[Node] = $LeftPan/Fishes.get_children()
@onready var weights: Control = $RightPan/Weights
@onready var coins: Array[Node] = $RightPan/Coins.get_children()

var _tween: Tween
var _tilt := 0.0:
	set(value):
		_tilt = value
		var arm := Vector2(ARM, 0).rotated(deg_to_rad(value))
		beam.rotation_degrees = value
		left_pan.position = -arm
		right_pan.position = arm


func _ready() -> void:
	_tilt = TILT_EMPTY


func weigh(icon: Texture2D, count: int, gold: int) -> void:
	for i in fishes.size():
		(fishes[i] as TextureRect).texture = icon
		(fishes[i] as Control).visible = i < count
	var coin_count := 1 + floori(float(gold) / GOLD_PER_COIN) if count > 0 else 0
	for i in coins.size():
		(coins[i] as Control).visible = i < coin_count
	weights.visible = count == 0
	var target := 0.0 if count > 0 else TILT_EMPTY
	if _tween and _tween.is_valid():
		_tween.kill()
	_tween = create_tween()
	_tween.tween_property(self, "_tilt", target, TILT_TIME).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
