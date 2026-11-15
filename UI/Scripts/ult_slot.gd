@tool
## Ô tuyệt kỹ: vòng tích luỹ (0–100) và trạng thái đầy phát sáng.
extends Control
class_name TWFUltSlot

@export var frame_charging: Texture2D
@export var frame_full: Texture2D
@onready var frame: TextureRect = $Frame
@onready var ring: TextureProgressBar = $ChargeRing
@export var start_charge := 55.0

func _ready() -> void:
	set_charge(start_charge)

func set_charge(percent: float) -> void:
	ring.value = percent
	frame.texture = frame_full if percent >= 100.0 else frame_charging
	frame.size = frame.texture.get_size()
	frame.position = (Vector2(size.x, size.x) - frame.size) * 0.5
