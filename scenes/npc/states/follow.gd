# res://npc/core/states/follow.gd
extends NPCState

## Đi theo follow_target: đi bộ khi hơi xa, chạy khi xa, dịch chuyển khi bị bỏ lại quá xa.

var _moving := false

func _enter() -> void:
	_moving = false

func _update(_delta: float) -> void:
	var n := npc()
	if check_flee():
		return
	if not n.is_following():
		change_state(fsm.states.idle)
		return

	var d := n.data
	var target := n.follow_target
	var dist := n.flat_distance(target.global_position)

	if d.follow_teleport_distance > 0.0 and dist > d.follow_teleport_distance:
		_teleport_near(n, target)
		return

	# Khoảng trễ giữa follow_distance và follow_stop_distance để không giật đi giật dừng
	if dist > d.follow_distance:
		_moving = true
	elif dist < d.follow_stop_distance:
		_moving = false

	if _moving:
		var running := dist > d.follow_run_distance
		n.move_to_point(target.global_position, d.run_speed if running else d.walk_speed, d.follow_stop_distance)
		n.play(n.anim_run if running else n.anim_walk)
	else:
		n.stop_moving()
		n.face_direction(target.global_position - n.global_position)
		n.play(n.anim_idle)

func _teleport_near(n: NPCCharacter, target: Node3D) -> void:
	var behind := Vector3.BACK
	if target is BaseCharacter:
		behind = -(target as BaseCharacter).forward()
	n.global_position = target.global_position + behind * n.data.follow_stop_distance
	n.reset_physics_interpolation()
