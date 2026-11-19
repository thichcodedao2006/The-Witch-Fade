extends PlayerState

func _enter() -> void:
	obj.set_sprinting(false)
	obj.change_animation("idle")

func _update(_delta: float) -> void:
	if control_dash():
		return
	#Control moving
	control_moving()
	#If not on floor change to fall
	if not obj.is_on_floor():
		change_state(fsm.states.fall)
