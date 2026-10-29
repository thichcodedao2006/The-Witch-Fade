# res://enemies/states/patrol.gd
extends EnemyState

func _enter() -> void:
	obj.change_animation("run")

func _update(_delta: float) -> void:
	var e := enemy()
	if can_see_player():
		change_state(fsm.states.chase)
		return
	if e.patrol_points.is_empty():
		change_state(fsm.states.idle)
		return
	if e.is_touch_wall() or e.is_can_fall():
		_next_point(e)
		return
	var point := e.patrol_points[e.patrol_index].global_position
	if move_to_point(point):
		_next_point(e)

func _next_point(e: EnemyCharacter) -> void:
	e.patrol_index = (e.patrol_index + 1) % e.patrol_points.size()
	change_state(fsm.states.idle)               # đứng chờ ở điểm tuần rồi đi tiếp
