extends EnemyState

## Ra một đòn do EnemyCharacter.pick_attack() chọn.
## Hướng đánh KHÓA lúc bắt đầu gồng: người chơi thấy quái gồng thì né sang bên được.
## Animation lấy theo từng đòn (EnemyAttack.anim), trống thì dùng anim_attack của quái.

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
	_elapsed += delta
	if not _casted and _elapsed >= _attack.windup:
		_casted = true
		e.skill_caster.cast_skill(_attack.skill, _dir, _point)
	if _casted and _elapsed >= _attack.windup + _attack.recover:
		change_state(fsm.states.chase)

func _anim_of(a: EnemyAttack, e: EnemyCharacter) -> String:
	return a.anim if a.anim != "" else e.anim_attack

func _dir_to_target(e: EnemyCharacter) -> Vector3:
	if not e.has_valid_target():
		return e.forward()
	var d := e.target.global_position - e.global_position
	d.y = 0.0
	return d.normalized() if d.length() > 0.01 else e.forward()
