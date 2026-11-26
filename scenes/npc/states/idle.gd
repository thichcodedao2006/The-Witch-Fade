# res://npc/core/states/idle.gd
extends NPCState

## Đứng chờ. Có quái thì bỏ chạy; đang đi theo ai thì đi theo; có cách đi lòng vòng thì chờ rồi đi.

var _wait := 0.0

func _enter() -> void:
	var n := npc()
	n.stop_moving()
	n.play(n.anim_idle)
	_wait = randf_range(n.data.wait_min, n.data.wait_max) if n.data else 2.0

func _update(delta: float) -> void:
	var n := npc()
	n.stop_moving()
	if n.is_scared() and fsm.states.has("scared"):
		change_state(fsm.states.scared)
		return
	if check_flee():
		return
	if n.is_following():
		change_state(fsm.states.follow)
		return
	if n.can_wander():
		_wait -= delta
		if _wait <= 0.0:
			change_state(fsm.states.wander)
