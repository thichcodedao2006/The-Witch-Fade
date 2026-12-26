extends NPCState

## Thực thể đang bay tới điểm neo: anim move. Tới nơi → Idle.

## Gần hơn khoảng này (mặt phẳng ngang) thì coi là đã tới.
@export var arrive_distance := 0.3

func _enter() -> void:
	npc().play(npc().anim_walk)

func _update(delta: float) -> void:
	var c := obj as Companion
	if c.has_maneuver():
		c.update_maneuver(delta)
		return
	if not c.is_following():
		change_state(fsm.states.idle)
		return

	var goal := c.hover_goal()
	if c.should_teleport(goal):
		c.teleport_to(goal)
		change_state(fsm.states.idle)
		return

	if c.flat_offset(goal) <= arrive_distance:
		change_state(fsm.states.idle)
		return

	c.fly_toward(goal)
	c.face_direction(goal - c.global_position)
	c.play(c.anim_walk)
