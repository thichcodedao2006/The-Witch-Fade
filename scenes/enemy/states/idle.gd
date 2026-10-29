# res://enemies/states/idle.gd
extends EnemyState

var _wait := 0.0

func _enter() -> void:
	obj.stop_horizontal()
	obj.change_animation("idle")
	_wait = enemy().data.patrol_wait if enemy().data else 1.0

func _update(delta: float) -> void:
	if can_see_player():
		change_state(fsm.states.chase)
		return
	if not enemy().patrol_points.is_empty():
		_wait -= delta
		if _wait <= 0.0:
			change_state(fsm.states.patrol)
