# res://enemies/core/states/chase.gd
extends EnemyState

## Đuổi theo mục tiêu.
## - Mất mục tiêu, mục tiêu chạy quá lose_range, hoặc đi quá xa nhà (leash): về nhà.
## - Có đòn đánh dùng được (đúng tầm, hết hồi chiêu): chuyển sang Attack.
## - Quái chưa có đòn (attacks trống): chỉ đuổi, chạm thân thì HitArea chạm thân lo gây đòn.

## Khoảng cách dừng lại trước mục tiêu (mét).
const STOP_DISTANCE := 1.0

func _enter() -> void:
	var e := enemy()
	# Quái hung hăng vào Chase do thấy người chơi: lấy người đó làm mục tiêu
	if not e.has_valid_target() and e.found_player:
		e.target = e.found_player
	if e.anim_run != "":
		obj.change_animation(e.anim_run)

func _update(_delta: float) -> void:
	var e := enemy()
	if _should_give_up(e):
		change_state(fsm.states.returnhome)
		return

	if fsm.states.has("attack") and e.pick_attack() != null:
		change_state(fsm.states.attack)
		return

	move_to_point(e.target.global_position, STOP_DISTANCE)

func _should_give_up(e: EnemyCharacter) -> bool:
	if not e.has_valid_target():
		return true
	if e.target.has_node("HealthComponent") and e.target.get_node("HealthComponent").is_dead:
		return true                                   # mục tiêu đã chết
	if e.data and e.distance_to_target() > e.data.lose_range:
		return true
	return e.is_too_far_from_home()
