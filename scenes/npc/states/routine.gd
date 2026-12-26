extends NPCState

## Sinh hoạt hằng ngày: chạy lịch NPCRoutine gắn cho NPC này (đi làm, bưng đồ, ngồi nghỉ…).
## Bị ngắt (nói chuyện, quái, cutscene) thì trả chỗ; quay lại sẽ làm tiếp bước đang dở.

var _step: RoutineStep = null

func _enter() -> void:
	_step = npc().routine.start_step() if npc().has_routine() else null

func _exit() -> void:
	if _step:
		_step.finish(npc())
	_step = null

func _update(delta: float) -> void:
	var n := npc()
	if check_flee():
		return
	if n.is_following():
		change_state(fsm.states.follow)
		return
	if _step == null:
		change_state(fsm.states.idle)
		return
	if _step.update(n, delta):
		_step.finish(n)
		n.routine.advance()
		_step = n.routine.start_step()
