class_name StagAttackState
extends EnemyState

## State tấn công của Mộc Hươu (gắn vào States/Attack trong wood_stag.tscn), làm theo QueenAttackState:
## cast chiêu tự quản lý timeline (WoodStagSkillBase), chờ chiêu báo xong, nghỉ recover rồi về Chase.

enum _Mode { NONE, SKILL, RECOVER, SHIFT }

var _mode := _Mode.NONE
var _attack: EnemyAttack = null
var _timer := 0.0
var _skill_ref: Node = null

func _stag() -> WoodStag:
	return obj as WoodStag

func _enter() -> void:
	_mode = _Mode.NONE
	_attack = null
	_skill_ref = null
	var s := _stag()
	if s == null:
		change_state(fsm.states.chase)
		return
	if s.consume_phase_shift():
		_begin_shift(s)
		return
	var picked := s.pick_attack()
	if picked == null:
		change_state(fsm.states.chase)
		return
	_cast(s, picked)

func _exit() -> void:
	var s := _stag()
	if s and _mode == _Mode.SHIFT and s.is_phase_shifting():
		s.abort_phase_shift()
	if s and _skill_ref != null and s.active_boss_skill == _skill_ref:
		s.cancel_active_skill()
	_skill_ref = null
	_mode = _Mode.NONE

func _update(delta: float) -> void:
	var s := _stag()
	if s == null:
		return
	if _mode != _Mode.SHIFT and s.consume_phase_shift():
		_begin_shift(s)
		return
	match _mode:
		_Mode.SKILL:
			if not s.is_forced_moving():
				s.stop_horizontal()
			if not _is_running(s):
				_on_skill_completed(s)
		_Mode.RECOVER:
			s.stop_horizontal()
			_timer -= delta
			if _timer <= 0.0:
				change_state(fsm.states.chase)
		_Mode.SHIFT:
			s.stop_horizontal()
			if not s.is_phase_shifting():
				_mode = _Mode.NONE
				change_state(fsm.states.chase)

## Vừa tụt dưới mốc máu: bỏ ngang chiêu / nhịp hồi đang chạy, vào cảnh hắc hóa.
func _begin_shift(s: WoodStag) -> void:
	if _skill_ref != null:
		s.cancel_active_skill()
		if _attack:
			s.on_attack_finished(_attack)
	_skill_ref = null
	_attack = null
	_mode = _Mode.SHIFT
	s.play_phase_shift()

## Cast thẳng một đòn (map test gọi để thử chiêu theo phím số).
func force_cast(attack: EnemyAttack) -> void:
	var s := _stag()
	if s == null or attack == null:
		return
	if _mode == _Mode.SKILL:
		s.cancel_active_skill()
	_cast(s, attack)

func _cast(s: WoodStag, attack: EnemyAttack) -> void:
	_attack = attack
	s.on_attack_started(attack)
	var dir := _dir_to_target(s)
	var point := s.target.global_position if s.has_valid_target() else s.global_position + dir * 4.0
	face(dir)
	s.stop_horizontal()
	if not s.skill_caster.cast_skill(attack.skill, dir, point):
		change_state(fsm.states.chase)
		return
	_skill_ref = s.active_boss_skill
	_mode = _Mode.SKILL
	if not _is_running(s):
		_on_skill_completed(s)

func _on_skill_completed(s: WoodStag) -> void:
	_skill_ref = null
	s.on_attack_finished(_attack)
	_mode = _Mode.RECOVER
	_timer = maxf(_attack.recover if _attack else 0.3, 0.05)
	s.play_anim(s.anim_idle)

func _is_running(s: WoodStag) -> bool:
	if _skill_ref == null or not is_instance_valid(_skill_ref) or s.active_boss_skill != _skill_ref:
		return false
	return _skill_ref.has_method("is_running") and _skill_ref.is_running()

func _dir_to_target(s: WoodStag) -> Vector3:
	if not s.has_valid_target():
		return s.forward()
	var d := s.target.global_position - s.global_position
	d.y = 0.0
	return d.normalized() if d.length() > 0.01 else s.forward()

## Boss không bị khựng khi trúng đòn.
func take_hit(_result: DamageResult) -> void:
	pass
