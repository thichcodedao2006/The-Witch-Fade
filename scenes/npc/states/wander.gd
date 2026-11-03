# res://npc/core/states/wander.gd
extends NPCState

## Đi tới điểm tuần tiếp theo hoặc một điểm ngẫu nhiên quanh nhà, rồi về Idle.

const MAX_LEG_TIME := 6.0
## Bỏ qua kiểm tra bị chặn ngay đầu chặng: RayCast cần một frame vật lý để quay theo hướng mới.
const BLOCK_GRACE := 0.15

var _point := Vector3.ZERO
var _time := 0.0

func _enter() -> void:
	var n := npc()
	_point = n.next_wander_point()
	_time = 0.0
	n.play(n.anim_walk)

func _update(delta: float) -> void:
	var n := npc()
	if check_flee():
		return
	if n.is_following():
		change_state(fsm.states.follow)
		return
	_time += delta
	var speed := n.data.walk_speed if n.data else 1.5
	var arrived := n.move_to_point(_point, speed)
	var blocked := _time > BLOCK_GRACE and n.is_path_blocked()
	if arrived or blocked or _time > MAX_LEG_TIME:
		change_state(fsm.states.idle)
