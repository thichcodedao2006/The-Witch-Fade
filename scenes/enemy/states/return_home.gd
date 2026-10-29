# res://enemies/states/return_home.gd   (tên node: ReturnHome)
extends EnemyState

func _enter() -> void:
	obj.change_animation("run")

func _update(_delta: float) -> void:
	var e := enemy()
	if move_to_point(e.home_position):
		e.reset_at_home()
		change_state(fsm.states.idle)
