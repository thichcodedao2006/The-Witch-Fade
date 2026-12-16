# res://player/states/player_hurt.gd   (tên node: Hurt)
extends PlayerState

@export var duration := 0.3          # thời gian mất điều khiển
@export var friction := 25.0         # m/s mỗi giây, càng lớn càng dừng nhanh

var _elapsed := 0.0

func _enter() -> void:
	_elapsed = 0.0
	obj.change_animation(Constants.Anim.HURT)
	AudioManager.play_at(&"player_hurt", obj.global_position)   # tiếng bị đánh
	if obj.skill_caster:
		obj.skill_caster.cancel_aim()

func _exit() -> void:
	pass

func _update(delta: float) -> void:
	_elapsed += delta
	var v := Vector2(obj.velocity.x, obj.velocity.z).move_toward(Vector2.ZERO, friction * delta)
	obj.velocity.x = v.x
	obj.velocity.z = v.y
	if _elapsed < duration:
		return
	if not obj.is_on_floor():
		change_state(fsm.states.fall)
	elif not control_moving():
		change_state(fsm.states.idle)
