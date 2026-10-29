# res://enemies/states/chase.gd
extends EnemyState

func _enter() -> void:
	obj.change_animation("run")

func _update(_delta: float) -> void:
	var e := enemy()
	if not e.has_valid_target() or e.distance_to_target() > e.data.lose_range \
			or e.is_too_far_from_home():
		change_state(fsm.states.returnhome)
		return
	if e.pick_attack() != null:
		change_state(fsm.states.attack)
		return
	move_to_point(e.target.global_position, 1.0)
