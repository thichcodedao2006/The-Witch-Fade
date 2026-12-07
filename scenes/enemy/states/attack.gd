extends EnemyState

## Ra một đòn do EnemyCharacter.pick_attack() chọn.
## Hướng đánh KHÓA lúc bắt đầu gồng: người chơi thấy quái gồng thì né sang bên được.
## Animation lấy theo từng đòn (EnemyAttack.anim), trống thì dùng anim_attack của quái.
## Xong đòn: báo Chase nghỉ EnemyData.rest_after_attack giây (lệch ±20%) rồi mới đuổi tiếp.
## Bị Choáng trong lúc gồng: mất đòn, về Chase (Chase đứng yên vì không đi được, không chọn đòn mới).

## Thời gian nghỉ lệch ngẫu nhiên chừng này để cả đàn không cùng nhịp.
const REST_JITTER := 0.2

var _attack: EnemyAttack
var _elapsed := 0.0
var _casted := false
var _dir := Vector3.MODEL_FRONT
var _point := Vector3.ZERO

func _enter() -> void:
	var e := enemy()
	_attack = e.pick_attack()
	_elapsed = 0.0
	_casted = false
	e.stop_horizontal()
	if _attack == null:
		change_state(fsm.states.chase)
		return
	_dir = _dir_to_target(e)
	_point = e.target.global_position if e.has_valid_target() else e.global_position
	face(_dir)
	e.play_anim(_anim_of(_attack, e))
	e.replay_animation()                 # hai đòn liền nhau vẫn chạy lại từ frame 0

func _update(delta: float) -> void:
	if _attack == null:
		return
	var e := enemy()
	e.stop_horizontal()                  # quái bay đang phanh dần: đứng yên hẳn khi ra đòn
	if not _casted and e.is_stunned():
		change_state(fsm.states.chase)   # bị Choáng lúc gồng: mất đòn
		return
	_elapsed += delta
	if not _casted and _elapsed >= _attack.windup:
		_casted = true
		e.skill_caster.cast_skill(_attack.skill, _dir, _point)
	if _casted and _elapsed >= _attack.windup + _attack.recover:
		_request_rest(e)
		change_state(fsm.states.chase)

func _request_rest(e: EnemyCharacter) -> void:
	if e.data == null or e.data.rest_after_attack <= 0.0:
		return
	var chase = fsm.states.get("chase")
	if chase and chase.has_method("rest"):
		chase.rest(e.data.rest_after_attack * randf_range(1.0 - REST_JITTER, 1.0 + REST_JITTER))

func _anim_of(a: EnemyAttack, e: EnemyCharacter) -> String:
	return a.anim if a.anim != "" else e.anim_attack

func _dir_to_target(e: EnemyCharacter) -> Vector3:
	if not e.has_valid_target():
		return e.forward()
	var d := e.target.global_position - e.global_position
	d.y = 0.0
	return d.normalized() if d.length() > 0.01 else e.forward()
