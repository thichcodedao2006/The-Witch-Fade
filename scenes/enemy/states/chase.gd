extends EnemyState

## Đuổi theo mục tiêu.
## - Mất mục tiêu, mục tiêu chạy quá lose_range, hoặc đi quá xa nhà (leash): về nhà.
## - Có đòn đánh dùng được (đúng tầm, hết hồi chiêu): chuyển sang Attack.
## - Quái chưa có đòn (attacks trống): chỉ đuổi, chạm thân thì HitArea chạm thân lo gây đòn.
## - EnemyData.hold_at_attack_range: tới tầm đòn thì đứng lại chờ hồi chiêu, không lấn vào người.
## - Vừa đánh xong (Attack gọi rest()): đứng nghỉ một lúc rồi mới đuổi tiếp.

## Khoảng cách dừng lại trước mục tiêu khi không giữ tầm đòn (mét).
const STOP_DISTANCE := 1.0
## Đứng ở chừng này phần tầm đòn để mục tiêu nhích nhẹ vẫn còn trong tầm.
const HOLD_RATIO := 0.85
## Đang đứng giữ tầm thì mục tiêu phải lùi xa thêm chừng này mới đuổi tiếp (tránh nhích tới lui).
const HOLD_MARGIN := 0.4

## Tiếng khi bắt đầu đuổi (cue "enemy_aggro_<id quái>", vd. ong vo ve): mỗi con cách nhau ít nhất
## chừng này giây, để chuyển qua lại Chase ↔ Attack không kêu liên tục.
const AGGRO_SOUND_COOLDOWN := 6.0

var _rest_left := 0.0
var _holding := false

func _play_aggro_sound(e: Node3D) -> void:
	var d: Variant = e.get("data")
	if not (d is EnemyData):
		return
	var now := Time.get_ticks_msec() / 1000.0
	if now - float(e.get_meta(&"aggro_sfx_t", -100.0)) < AGGRO_SOUND_COOLDOWN:
		return
	e.set_meta(&"aggro_sfx_t", now)
	AudioManager.play_follow(StringName("enemy_aggro_%s" % (d as EnemyData).id), e)

## Attack gọi ngay trước khi chuyển về Chase.
func rest(seconds: float) -> void:
	_rest_left = maxf(seconds, 0.0)

func _enter() -> void:
	var e := enemy()
	# Quái hung hăng vào Chase do thấy người chơi: lấy người đó làm mục tiêu
	if not e.has_valid_target() and e.found_player and e.can_target_player():
		e.target = e.found_player
	_holding = false
	e.play_anim(e.anim_chase)
	_play_aggro_sound(e)

func _update(delta: float) -> void:
	var e := enemy()
	if _should_give_up(e):
		_rest_left = 0.0
		change_state(fsm.states.returnhome)
		return

	if _rest_left > 0.0:
		_rest_left -= delta
		_stand(e)
		return

	if fsm.states.has("attack") and e.pick_attack() != null:
		change_state(fsm.states.attack)
		return

	var hold := _hold_distance(e)
	if hold <= 0.0:
		move_to_point(e.target.global_position, STOP_DISTANCE, e.anim_chase, e.anim_chase_still)
		return

	var dist := e.distance_to_target()
	if dist <= hold or (_holding and dist <= hold + HOLD_MARGIN):
		_holding = true
		_stand(e)
		return
	_holding = false
	move_to_point(e.target.global_position, hold, e.anim_chase, e.anim_chase_still)

## Đứng tại chỗ (quái bay phanh dần), quay mặt về mục tiêu.
func _stand(e: EnemyCharacter) -> void:
	e.stop_moving()
	var d := e.target.global_position - e.global_position
	d.y = 0.0
	if d.length() > 0.01:
		e.face_direction(d.normalized())
	e.play_anim(e.anim_chase_still)

## Khoảng đứng lại theo đòn gần nhất dùng được ở phase hiện tại. 0 = không giữ tầm.
func _hold_distance(e: EnemyCharacter) -> float:
	if e.data == null or not e.data.hold_at_attack_range:
		return 0.0
	var best := INF
	for a in e.data.attacks:
		if a == null or a.skill == null or not a.allowed_in_phase(e.phase):
			continue
		best = minf(best, a.max_range)
	return best * HOLD_RATIO if best < INF else 0.0

func _should_give_up(e: EnemyCharacter) -> bool:
	if not e.has_valid_target():
		return true
	if e.target.has_node("HealthComponent") and e.target.get_node("HealthComponent").is_dead:
		return true                                   # mục tiêu đã chết
	if e.has_lost_target():
		return true
	return e.is_too_far_from_home()
