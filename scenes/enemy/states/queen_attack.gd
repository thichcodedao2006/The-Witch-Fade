class_name QueenAttackState
extends EnemyState

## State tấn công riêng cho Ong chúa (gắn vào States/Attack trong queen_bee.tscn):
## - Chạy chiêu tự quản lý timeline (QueenSkillBase) và chờ tới khi chiêu báo xong.
## - Vừa bước sang Phase 2: cast chiêu chuyển GĐ "Tổ Vỡ" (q.transition_skill) trước mọi đòn khác.
## - Phase 2 rút recover (×0.75).

enum _Mode { NONE, SKILL, RECOVER }

@export var phase2_recover_mult := 0.75

var _mode := _Mode.NONE
var _attack: EnemyAttack = null
var _timer := 0.0
var _skill_ref: Node = null

func _queen() -> QueenBee:
	return obj as QueenBee

func _enter() -> void:
	_mode = _Mode.NONE
	_attack = null
	_timer = 0.0
	_skill_ref = null

	var q := _queen()
	if q == null:
		change_state(fsm.states.chase)
		return

	if q.consume_enrage_pending():
		_begin_enrage(q)
		return

	var picked := q.pick_attack()
	if picked == null:
		change_state(fsm.states.chase)
		return
	_begin_skill(q, picked)

func _exit() -> void:
	var q := _queen()
	if q and q.active_boss_skill == _skill_ref and _skill_ref != null:
		q.cancel_active_skill()
	_skill_ref = null
	_mode = _Mode.NONE

func _update(delta: float) -> void:
	var q := _queen()
	if q == null:
		return
	# Vừa đủ máu sang Phase 2: bỏ ngang đòn / nhịp hồi đang chạy, vào chiêu chuyển GĐ ngay.
	if q.consume_enrage_pending():
		_begin_enrage(q)
		return

	match _mode:
		_Mode.SKILL:
			if not q.is_forced_moving():
				q.stop_horizontal()
			if not _is_active_skill_running(q):
				_on_skill_completed(q)

		_Mode.RECOVER:
			q.stop_horizontal()
			_timer -= delta
			if _timer <= 0.0:
				change_state(fsm.states.chase)

# =================== Các pha nội bộ ===================

func _begin_enrage(q: QueenBee) -> void:
	AudioManager.play_follow(&"queen_bee_roar", q)    # gầm chuyển Phase 2
	_skill_ref = null
	q.cancel_active_skill()
	if q.transition_skill == null:
		q.apply_phase_visual()
		change_state(fsm.states.chase)
		return
	_cast(q, null, q.transition_skill)

func _begin_skill(q: QueenBee, attack: EnemyAttack) -> void:
	_cast(q, attack, attack.skill)

func _cast(q: QueenBee, attack: EnemyAttack, skill: SkillData) -> void:
	_attack = attack
	var dir := _dir_to_target(q)
	var point := q.target.global_position if q.has_valid_target() else (q.global_position + dir * 4.0)
	face(dir)
	q.stop_horizontal()

	if not q.skill_caster.cast_skill(skill, dir, point):
		if attack == null:
			q.apply_phase_visual()
		change_state(fsm.states.chase)
		return

	_skill_ref = q.active_boss_skill
	_mode = _Mode.SKILL
	if not _is_active_skill_running(q):
		_on_skill_completed(q)

func _on_skill_completed(q: QueenBee) -> void:
	_skill_ref = null
	if q.consume_enrage_pending():
		_begin_enrage(q)
		return
	_mode = _Mode.RECOVER
	var base_recover := _attack.recover if _attack else 0.5
	var mult := phase2_recover_mult if q.phase >= 1 else 1.0
	_timer = maxf(base_recover * mult, 0.1)
	q.play_anim(q.anim_idle)

func _is_active_skill_running(q: QueenBee) -> bool:
	if _skill_ref == null or not is_instance_valid(_skill_ref):
		return false
	if q.active_boss_skill != _skill_ref:
		return false
	return _skill_ref.has_method("is_running") and _skill_ref.is_running()

func _dir_to_target(q: QueenBee) -> Vector3:
	if not q.has_valid_target():
		return q.forward()
	var d := q.target.global_position - q.global_position
	d.y = 0.0
	return d.normalized() if d.length() > 0.01 else q.forward()
