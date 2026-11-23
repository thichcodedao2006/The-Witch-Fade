class_name WaitStep
extends CutsceneStep

@export var duration := 1.0

func run() -> void:
	await get_tree().create_timer(duration).timeout
