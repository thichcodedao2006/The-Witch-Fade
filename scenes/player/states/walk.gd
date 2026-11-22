extends PlayerState

func _enter() -> void:
	obj.set_sprinting(false)
	obj.change_animation("walk")

func _update(_delta: float) -> void:
	if control_dash():
		return
	if not control_moving():
		change_state(fsm.states.idle)
		return
	if not obj.is_on_floor():
		change_state(fsm.states.fall)
