extends EnemyState

## Đi lang thang thẳng về phía trước. Gặp tường hoặc mép vực thì quay đầu.
## Đi quá xa vị trí gốc thì quay về hướng nhà. Thấy người chơi thì đuổi.

func _enter() -> void:
	var e := enemy()
	e.play_anim(e.anim_run)
	e.enable_check_player_in_sight()

func _update(_delta: float) -> void:
	var e := enemy()

	if can_see_player():
		face(_flat_dir(e.global_position, e.target.global_position))
		change_state(fsm.states.chase)
		return

	if e.is_touch_wall() or (e.is_on_floor() and e.is_can_fall()):
		e.turn_around()
	elif e.is_too_far_from_home():
		face(_flat_dir(e.global_position, e.home_position))

	if e.is_rooted():
		e.stop_horizontal()
		return

	var step := e.forward() * e.get_move_speed()
	e.velocity.x = step.x
	e.velocity.z = step.z

func _flat_dir(from: Vector3, to: Vector3) -> Vector3:
	var d := to - from
	d.y = 0.0
	return d.normalized() if d.length() > 0.01 else Vector3.ZERO
