extends PlayerState

## Chạy nhanh: chỉ trên mặt đất, giữ phím "sprint" và có hướng di chuyển.
## Thả phím sprint thì control_moving() tự chuyển về Run.

func _enter() -> void:
	obj.set_sprinting(true)
	obj.change_animation("sprint")

func _update(_delta: float) -> void:
	if control_dash():
		return
	if not control_moving():
		change_state(fsm.states.idle)
		return
	if not obj.is_on_floor():
		change_state(fsm.states.fall)
	# (Sau này) trừ thể lực ở đây, hết thì change_state(fsm.states.run)
