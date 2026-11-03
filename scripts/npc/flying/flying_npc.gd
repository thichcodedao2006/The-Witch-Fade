# res://npc/core/flying_npc.gd
class_name FlyingNPC
extends NPCCharacter

## NPC bay: không trọng lực, lơ lửng ở độ cao cố định so với chỗ đặt, bay thẳng qua vực.

## Độ cao lơ lửng so với chỗ đặt trong map (mét).
@export var hover_height := 2.0
## Độ nhanh bám về độ cao lơ lửng.
@export var height_follow := 4.0

var _hover_y := 0.0

func _ready() -> void:
	gravity_enabled = false
	_hover_y = global_position.y + hover_height
	super._ready()

func move_to_point(point: Vector3, speed: float, arrive_distance := 0.3) -> bool:
	var arrived := super.move_to_point(point, speed, arrive_distance)
	_keep_height()
	return arrived

func stop_moving() -> void:
	super.stop_moving()
	_keep_height()

## NPC bay không bị mép vực chặn.
func is_path_blocked() -> bool:
	return is_on_wall()

func _keep_height() -> void:
	velocity.y = (_hover_y - global_position.y) * height_follow
