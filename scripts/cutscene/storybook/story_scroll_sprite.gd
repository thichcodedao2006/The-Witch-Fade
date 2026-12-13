class_name StoryScrollSprite
extends Sprite2D

## Lớp nền lặp ngang trôi chậm (vòm hành lang lùi dần khi lính đi qua).
@export var speed := 6.0       ## pixel/giây, dương = trôi sang trái
@export var running := true

var _x := 0.0

func _ready() -> void:
	region_enabled = true
	texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	centered = false
	if texture:
		region_rect = Rect2(0, 0, texture.get_width(), texture.get_height())

func _process(dt: float) -> void:
	if not running or texture == null:
		return
	_x = fposmod(_x + speed * dt, texture.get_width())
	region_rect.position.x = _x
