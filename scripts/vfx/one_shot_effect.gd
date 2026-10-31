class_name OneShotEffect
extends Node3D

## Gốc của scene hiệu ứng chạy một lần: tự chạy mọi AnimatedSprite3D và GPUParticles3D con,
## rồi tự xóa sau lifetime giây.

@export var lifetime := 0.6

func _ready() -> void:
	for s in find_children("*", "AnimatedSprite3D", true, false):
		(s as AnimatedSprite3D).play()
	for p in find_children("*", "GPUParticles3D", true, false):
		(p as GPUParticles3D).restart()
	get_tree().create_timer(lifetime, false).timeout.connect(queue_free)
