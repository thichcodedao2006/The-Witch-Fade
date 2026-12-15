class_name QueenEvadeSkill
extends QueenSkillBase

## Nội tại Lùi né (GĐ1): người chơi vào trong 3 m → đập cánh hất gió (VFX_QB_Hop_Gust)
## rồi vọt lùi 6 m trong 0,45 s, hướng ngược người chơi. Tầm kích hoạt đặt ở EnemyAttack.max_range.

@export var distance := 6.0
@export var duration := 0.45
@export var gust_delay := 0.15
@export var gust_radius := 2.9

func _run(_dir: Vector3, _target: Vector3) -> void:
	_face(_target_pos())
	_anim("move")
	_shock(q.global_position, gust_radius, &"white")
	_shake(2.0)
	if not await _wait(gust_delay):
		return

	var away := -_dir_to(_target_pos())
	var vel := away * (distance / duration)
	var t := 0.0
	while t < duration:
		var k := 1.0 - t / duration          # ease-out: nhanh lúc đầu, chậm dần
		q.set_forced_move(Vector2(vel.x, vel.z) * (0.5 + k))
		await get_tree().physics_frame
		if not _ok():
			return
		t += get_physics_process_delta_time()
		if t > 0.08 and q.is_on_wall():
			break
	q.clear_forced_move()
	_face(_target_pos())
	_anim(q.anim_idle)
