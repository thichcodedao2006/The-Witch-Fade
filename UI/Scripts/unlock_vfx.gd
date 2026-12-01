## Hiệu ứng mở khoá (sprite sheet 8×6, 30 fps): khung 0..hold_frames-1 = đang giữ chuột,
## phần còn lại = bùng nổ. Gọi set_hold(0..1) mỗi frame khi giữ, play_burst() khi đủ.
extends Control
class_name TWFUnlockVFX

signal finished

@export var hold_frames := 26
@export var total_frames := 42
@export var fps := 30.0

@onready var sprite: Sprite2D = $Sprite

var _burst := false
var _t := 0.0

func _ready() -> void:
	visible = false
	sprite.position = size * 0.5
	set_process(false)

func set_hold(progress: float) -> void:
	_burst = false
	visible = progress > 0.0
	sprite.frame = clampi(int(progress * (hold_frames - 1)), 0, hold_frames - 1)

func cancel() -> void:
	_burst = false
	visible = false
	set_process(false)

func play_burst() -> void:
	_burst = true
	_t = 0.0
	visible = true
	sprite.frame = hold_frames
	set_process(true)

func _process(delta: float) -> void:
	if not _burst:
		return
	_t += delta
	var f := hold_frames + int(_t * fps)
	if f >= total_frames:
		cancel()
		finished.emit()
		return
	sprite.frame = f
