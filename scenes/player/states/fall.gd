# res://scenes/player/states/fall.gd
extends PlayerState

## Rơi ít nhất bao lâu (giây) thì chạm đất mới chạy anim tiếp đất (land).
## Ngắn hơn (bước hụt bậc thấp): về Idle / Walk như cũ.
@export var land_min_time := 0.35

var _time := 0.0

func _enter() -> void:
	_time = 0.0
	obj.change_animation("fall")

func _update(delta: float) -> void:
	_time += delta
	var land: FSMState = fsm.states.get("land")
	if obj.is_on_floor() and land and _time >= land_min_time:
		change_state(land)
		return
	var is_moving: bool = control_moving()
	if obj.is_on_floor():
		if not is_moving:
			change_state(fsm.states.idle)
