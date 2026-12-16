# res://enemies/core/states/idle.gd
extends EnemyState

## Đứng chờ.
## - Thấy người chơi (khi đang hung hăng) thì đuổi.
## - Có cách đi tuần (patrol_points hoặc wander_radius) thì chờ patrol_wait rồi đi tiếp.

var _wait := 0.0

func _enter() -> void:
	var e := enemy()
	e.stop_moving()
	if e.anim_idle != "":
		obj.change_animation(e.anim_idle)
	_wait = e.data.patrol_wait if e.data else 1.0
	# Đi lòng vòng: thời gian đứng chờ lệch ngẫu nhiên để nhiều con không cùng nhịp
	if e.patrol_points.is_empty():
		_wait *= randf_range(0.6, 1.4)
	# Vừa bị chặn khi đi tuần: chỉ khựng lại một chút rồi quay đầu
	if e.quick_turn:
		e.quick_turn = false
		_wait = minf(_wait, randf_range(0.3, 0.6))

func _update(delta: float) -> void:
	if can_see_player():
		change_state(fsm.states.chase)
		return
	if enemy().can_wander():
		_wait -= delta
		if _wait <= 0.0:
			change_state(fsm.states.patrol)
