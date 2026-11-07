# res://enemies/states/attack.gd
extends EnemyState

var _attack: EnemyAttack
var _elapsed := 0.0
var _casted := false

func _enter() -> void:
	var e := enemy()
	_attack = e.pick_attack()
	_elapsed = 0.0
	_casted = false
	e.stop_horizontal()
	print("[DBG-ATK] %s vào Attack | đòn: %s | cách: %.2f" % [e.name, _attack.skill.id if _attack else "null", e.distance_to_target()])  # DEBUG tạm
	if _attack == null:
		change_state(fsm.states.chase)
		return
	face(_dir_to_target(e))
	obj.change_animation("attack")

func _update(delta: float) -> void:
	if _attack == null:
		return
	var e := enemy()
	_elapsed += delta
	if not _casted and _elapsed >= _attack.windup:
		_casted = true
		var point := e.target.global_position if e.has_valid_target() else e.global_position
		var ok := e.skill_caster.cast_skill(_attack.skill, _dir_to_target(e), point)
		print("[DBG-ATK] %s cast %s → %s" % [e.name, _attack.skill.id, ok])  # DEBUG tạm
	if _casted and _elapsed >= _attack.windup + _attack.recover:
		change_state(fsm.states.chase)

func _dir_to_target(e: EnemyCharacter) -> Vector3:
	if not e.has_valid_target():
		return e.forward()
	var d := e.target.global_position - e.global_position
	d.y = 0.0
	return d.normalized() if d.length() > 0.01 else e.forward()
