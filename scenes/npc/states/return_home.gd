# res://npc/core/states/return_home.gd   (tên node: ReturnHome)
extends NPCState

## Hết sợ thì về chỗ đặt ban đầu. Quá lâu không về được thì coi như đã về.

const MAX_TIME := 10.0
var _time := 0.0

func _enter() -> void:
	_time = 0.0
	npc().play(npc().anim_walk)

func _update(delta: float) -> void:
	var n := npc()
	if check_flee():
		return
	_time += delta
	var speed := n.data.walk_speed if n.data else 1.5
	if n.move_to_point(n.home_position, speed, 0.5) or _time > MAX_TIME:
		change_state(fsm.states.idle)
