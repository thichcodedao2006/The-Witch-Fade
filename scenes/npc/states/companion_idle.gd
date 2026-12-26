extends NPCState

## Thực thể ở điểm neo: anim idle, nhấp nhô tại chỗ, nhìn cùng hướng Player.
## Điểm neo đi xa hơn leave_distance → Follow. Không đi theo ai → đứng yên tại chỗ.

## Phải > arrive_distance của Follow để có vùng trễ, không giật qua lại.
@export var leave_distance := 0.8

func _enter() -> void:
	npc().play(npc().anim_idle)

func _update(delta: float) -> void:
	var c := obj as Companion
	if c.has_maneuver():
		c.update_maneuver(delta)
		return
	if not c.is_following():
		c.stop_moving()
		c.play(c.anim_idle)
		return

	var goal := c.hover_goal()
	if c.should_teleport(goal):
		c.teleport_to(goal)
		return

	if c.flat_offset(goal) > leave_distance:
		change_state(fsm.states.follow)
		return

	c.fly_toward(goal)       # vẫn bám nhẹ để giữ đúng chỗ và nhấp nhô
	c.face_like_owner()
	c.play(c.anim_idle)
