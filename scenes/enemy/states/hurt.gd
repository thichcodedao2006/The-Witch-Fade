# res://enemies/core/states/hurt.gd
extends EnemyState

## Khựng sau khi trúng đòn có lực: trượt chậm dần theo ma sát.
## Bị hất lên thì giữ Hurt cho tới khi chạm đất (quái bay không bị hất lên, thoát sau duration).

@export var duration := 0.25
## Ma sát làm chậm vận tốc ngang (m/s²).
@export var friction := 25.0

var _time := 0.0

func _enter() -> void:
	_time = duration
	var e := enemy()
	if e.anim_hurt != "":
		obj.change_animation(e.anim_hurt)

func _update(delta: float) -> void:
	var e := enemy()
	var h := Vector2(e.velocity.x, e.velocity.z).move_toward(Vector2.ZERO, friction * delta)
	e.velocity.x = h.x
	e.velocity.z = h.y

	_time -= delta
	var airborne := e.is_airborne()
	if _time > 0.0 or airborne:
		return
	if e.is_hostile and e.has_valid_target():
		change_state(fsm.states.chase)
	else:
		change_state(fsm.states.idle)
