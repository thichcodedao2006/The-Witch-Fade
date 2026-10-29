# res://enemies/states/hurt.gd
extends EnemyState

@export var duration := 0.25
@export var friction := 25.0        # m/s mỗi giây, càng lớn càng dừng nhanh

var _elapsed := 0.0

func _enter() -> void:
	_elapsed = 0.0
	obj.change_animation("hurt")

func _update(delta: float) -> void:
	_elapsed += delta
	var v := Vector2(obj.velocity.x, obj.velocity.z).move_toward(Vector2.ZERO, friction * delta)
	obj.velocity.x = v.x
	obj.velocity.z = v.y
	if _elapsed >= duration:
		change_state(fsm.states.chase if can_see_player() else fsm.states.idle)
