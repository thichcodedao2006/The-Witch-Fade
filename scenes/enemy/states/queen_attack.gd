class_name QueenAttackState
extends EnemyState

## State tấn công riêng cho Ong chúa (gắn vào States/Attack trong queen_bee.tscn):
## - Hỗ trợ skill tự quản lý timeline + di chuyển lướt (QBEE-01) và skill cơ bản.
## - Nhịp gầm Cuồng nộ (~0.9 s anim phase2/enrage) khi vừa bước sang Phase 2.
## - Phase 2 rút recover (×0.75) và nối thẳng combo Lao chích (QBEE-01) → Phóng độc (QBEE-02).

enum _Mode { NONE, ENRAGE, SKILL, COMBO_GAP, RECOVER }

@export var enrage_anim := "enrage"
@export var enrage_duration := 0.9
@export var phase2_recover_mult := 0.75
@export var combo_source_skill_id: StringName = &"QBEE-01"
@export var combo_followup_skill_id: StringName = &"QBEE-02"
@export var combo_gap_time := 0.12

var _mode := _Mode.NONE
var _attack: EnemyAttack = null
var _timer := 0.0
var _in_combo := false
var _skill_ref: Node = null

func _queen() -> QueenBee:
	return obj as QueenBee

func _enter() -> void:
	_mode = _Mode.NONE
	_attack = null
	_timer = 0.0
	_in_combo = false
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
	_begin_skill(q, picked, false)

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

	match _mode:
		_Mode.ENRAGE:
			q.stop_horizontal()
			_timer -= delta
			if _timer <= 0.0:
				change_state(fsm.states.chase)

		_Mode.SKILL:
			if not q.is_forced_moving():
				q.stop_horizontal()
			if not _is_active_skill_running(q):
				_on_skill_completed(q)

		_Mode.COMBO_GAP:
			q.stop_horizontal()
			_timer -= delta
			if _timer <= 0.0:
				if _has_living_target(q):
					var followup := q.get_attack_by_skill_id(combo_followup_skill_id)
					if followup and followup.skill:
						_begin_skill(q, followup, true)
						return
				_begin_recover(q)

		_Mode.RECOVER:
			q.stop_horizontal()
			_timer -= delta
			if _timer <= 0.0:
				if q.consume_enrage_pending():
					_begin_enrage(q)
				else:
					change_state(fsm.states.chase)

# =================== Các pha nội bộ ===================

func _begin_enrage(q: QueenBee) -> void:
	_mode = _Mode.ENRAGE
	_timer = enrage_duration
	q.clear_forced_move()
	if q.has_valid_target():
		face(_dir_to_target(q))
	q.play_anim(enrage_anim)
	q.replay_animation()

func _begin_skill(q: QueenBee, attack: EnemyAttack, is_combo: bool) -> void:
	_attack = attack
	_in_combo = is_combo
	var dir := _dir_to_target(q)
	var point := q.target.global_position if q.has_valid_target() else (q.global_position + dir * 4.0)
	face(dir)
	q.stop_horizontal()

	var launched := false
	if is_combo:
		launched = _cast_combo_followup(q, attack.skill, dir, point)
	else:
		launched = q.skill_caster.cast_skill(attack.skill, dir, point)
		if launched:
			q.record_skill_used(attack.skill.id)

	if not launched:
		change_state(fsm.states.chase)
		return

	_skill_ref = q.active_boss_skill
	_mode = _Mode.SKILL
	if not _is_active_skill_running(q):
		_on_skill_completed(q)

## Phase 2 combo: ưu tiên gọi qua SkillCaster nếu hết hồi chiêu; nếu đang hồi thì
## kích hoạt trực tiếp SkillInstance đã gắn trên SkillCaster để combo luôn ra đều.
func _cast_combo_followup(q: QueenBee, skill_data: SkillData, dir: Vector3, point: Vector3) -> bool:
	if q.skill_caster == null or skill_data == null:
		return false
	if q.skill_caster.cast_skill(skill_data, dir, point):
		return true
	for child in q.skill_caster.get_children():
		var inst := child as SkillInstance
		if inst and inst.data == skill_data:
			inst.execute(skill_data.min_level, dir, point)
			return true
	return false

func _on_skill_completed(q: QueenBee) -> void:
	_skill_ref = null
	if q.consume_enrage_pending():
		_begin_enrage(q)
		return

	var should_combo := (
		not _in_combo
		and q.phase >= 1
		and _attack != null
		and _attack.skill != null
		and _attack.skill.id == combo_source_skill_id
		and _has_living_target(q)
	)
	if should_combo:
		_mode = _Mode.COMBO_GAP
		_timer = combo_gap_time
		q.play_anim(q.anim_idle)
		return

	_begin_recover(q)

func _begin_recover(q: QueenBee) -> void:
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

func _has_living_target(q: QueenBee) -> bool:
	if not q.has_valid_target():
		return false
	var hp := q.target.get_node_or_null("HealthComponent") as HealthComponent
	return hp == null or not hp.is_dead

func _dir_to_target(q: QueenBee) -> Vector3:
	if not q.has_valid_target():
		return q.forward()
	var d := q.target.global_position - q.global_position
	d.y = 0.0
	return d.normalized() if d.length() > 0.01 else q.forward()
