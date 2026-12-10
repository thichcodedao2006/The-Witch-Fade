# res://scenes/player/states/land.gd
extends PlayerState

## Tiếp đất sau khi rơi: anim land (12 khung · 16 fps).
##   Khung 2 (impact_time): gối chạm đất → rung camera. Vòng bụi do FootstepDust bắn (mức "land").
##   Từ free_time (khung 6, bắt đầu đứng dậy): đi / lướt được, ngắt anim luôn.
##   Hết anim: về Idle.

@export var anim := "land"
## Lúc gối chạm đất: khung 2 ở 16 fps.
@export var impact_time := 0.125
## Từ lúc này người chơi điều khiển được: khung 6 ở 16 fps.
@export var free_time := 0.375
@export var shake_strength := 0.12
@export var shake_time := 0.15

var _time := 0.0
var _length := 0.75
var _shaken := false

func _enter() -> void:
	_time = 0.0
	_shaken = false
	obj.stop_horizontal()
	obj.change_animation(anim)
	var n: float = obj.get_animation_length(anim)
	_length = n if n > 0.0 else 0.75
	obj.lock_movement(free_time)

func _update(delta: float) -> void:
	_time += delta
	if not _shaken and _time >= impact_time:
		_shaken = true
		get_tree().call_group(Constants.Groups.CAMERA_RIG, &"shake", shake_strength, shake_time)
		AudioManager.play_at(&"player_land", obj.global_position)
	if not obj.is_on_floor():
		change_state(fsm.states.fall)
		return
	if _time >= free_time:
		if control_dash():
			return
		if control_moving():
			return                               # đang ở trên đất: control_moving tự chuyển sang Walk / Sprint
	else:
		obj.stop_horizontal()
	if _time >= _length:
		change_state(fsm.states.idle)
