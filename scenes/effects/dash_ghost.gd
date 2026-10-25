# ghost.gd
extends Sprite3D

@export var fade_time := 0.5

func _ready() -> void:
	var tween := create_tween()
	tween.tween_property(self, "modulate:a", 0.0, fade_time) \
		.from(1.0) \
		.set_trans(Tween.TRANS_QUART) \
		.set_ease(Tween.EASE_OUT)
	tween.tween_callback(queue_free)
