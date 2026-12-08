class_name AmbushSwoopStep
extends CutsceneStep

## CutsceneStep gọi Khu1AmbushController thả bầy ong từ trên cao ập xuống Tầng 1.

@export var controller: Khu1AmbushController
@export var shake_strength: float = 0.16
@export var shake_duration: float = 0.35


func run() -> void:
	if controller == null:
		push_warning("%s: chưa gán Khu1AmbushController" % name)
		return
	if shake_strength > 0.0:
		get_tree().call_group(Constants.Groups.CAMERA_RIG, "shake", shake_strength, shake_duration)
	await controller.spawn_ambush_swoop()
