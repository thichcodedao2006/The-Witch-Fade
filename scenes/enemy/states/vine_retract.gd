extends EnemyState

## State ReturnHome của Dây leo ký sinh (Vine): không đi về nhà (mọc tại chỗ) mà thu dây về
## (anim retract) rồi về Idle = ẩn mình chờ phục kích lần sau. Không hồi máu.

var _time := 0.0

func _enter() -> void:
	var v := obj as Vine
	v.stop_moving()
	v.play_anim(v.anim_retract)
	v.replay_animation()
	v.spawn_dust(0.7)
	_time = v.get_animation_length(v.anim_retract)

func _update(delta: float) -> void:
	var v := obj as Vine
	v.stop_moving()
	_time -= delta
	if _time <= 0.0:
		v.reset_at_home()
		change_state(fsm.states.idle)
