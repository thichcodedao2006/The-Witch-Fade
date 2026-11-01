# status_vfx.gd — gắn vào node gốc của scene hiệu ứng trạng thái
extends Node3D

## Hiệu ứng trạng thái lặp liên tục; StatusComponent gọi finish() khi hiệu ứng hết.

@export var fade_time := 0.2

func finish() -> void:
	var tween := create_tween()
	for s in find_children("*", "SpriteBase3D", true, false):
		tween.parallel().tween_property(s, "modulate:a", 0.0, fade_time)
	tween.tween_callback(queue_free)
