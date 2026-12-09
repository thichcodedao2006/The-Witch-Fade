class_name QueenBeeChargeSkill
extends QueenSkillBase

## Chiêu 4 GĐ2 · Đàn ong xung trận:
## 3 đợt ong xếp hàng ngang (8 / 8 / 9 con, cách nhau 1,1 m) ở mép dải dài 18 m qua chỗ người chơi,
## hiện mờ 0,6 s (vạch báo) rồi lao thẳng 12 m/s. Đợt 1 từ phía boss, đợt 2 vuông góc,
## đợt 3 gọng kìm: 2 hàng lệch ±1,3 rad. Suốt chiêu boss bắn 1 gai mật mỗi 0,55 s.

@export var bee_scene: PackedScene
@export var spike_scene: PackedScene
@export var wave_sizes: Array[int] = [8, 8, 9]
@export var wave_gap := 1.6
@export var bee_spacing := 1.1
@export var strip_length := 18.0
@export var bee_speed := 12.0
## Máu mỗi con ong lao (người chơi đánh được).
@export var bee_hp := 20.0
@export var hold := 0.6
## Ong lao hết dải rồi còn sống thêm bao lâu (giây).
@export var bee_extra_life := 0.3
@export var pincer_angle := 1.3
@export var spike_interval := 0.55
@export var spike_power_ratio := 0.5
@export var spike_speed := 15.0
@export var spike_range := 22.0
@export var after_wait := 1.2

func _run(_dir: Vector3, _target: Vector3) -> void:
	_face(_target_pos())
	_anim("summon")
	_vfx_follow(&"call", 0.1)
	var t := 0.0
	var next_wave := 0.0
	var spike_t := 0.0
	var wave := 0
	var end_t := wave_gap * (wave_sizes.size() - 1) + hold + strip_length / bee_speed + after_wait
	while t < end_t:
		if wave < wave_sizes.size() and t >= next_wave:
			_launch_wave(wave)
			wave += 1
			next_wave += wave_gap
		spike_t += get_physics_process_delta_time()
		if spike_t >= spike_interval:
			spike_t = 0.0
			_face(_target_pos())
			_fire(spike_scene, _dir_to(_target_pos(), _sting_pos()), spike_speed,
				data.get_power(_level) * spike_power_ratio, spike_range)
		await get_tree().physics_frame
		if not _ok():
			return
		t += get_physics_process_delta_time()
	_anim(q.anim_idle)

func _launch_wave(w: int) -> void:
	_anim("summon")
	var base := _dir_to(_target_pos())
	var n := wave_sizes[w]
	if w == 0:
		_spawn_line(base, n)
	elif w == 1:
		_spawn_line(_rot(base, PI * 0.5 * (1.0 if randf() < 0.5 else -1.0)), n)
	else:
		_spawn_line(_rot(base, pincer_angle), n / 2)
		_spawn_line(_rot(base, -pincer_angle), n - n / 2)

## Hàng n con vuông góc với dir, đứng cách người chơi nửa dải, lao theo dir qua người chơi.
func _spawn_line(dir: Vector3, n: int) -> void:
	var center := _on_ground(_target_pos()) - dir * strip_length * 0.5
	var side := dir.cross(Vector3.UP).normalized()
	_line(center, dir, strip_length, n * bee_spacing, COL_HONEY, hold)
	for i in n:
		var pos := center + side * (i - (n - 1) * 0.5) * bee_spacing
		var bee := spawn_entity(bee_scene, pos, _level, dir, func(e: SkillEntity) -> void:
			e.set(&"charge_dir", dir)
			e.set(&"hold_time", hold)
			e.set(&"speed", bee_speed)
			e.set(&"life", strip_length / bee_speed + bee_extra_life)
			var hp := e.get_node_or_null(^"HealthComponent") as HealthComponent
			if hp:
				hp.max_health = bee_hp)
		if bee:
			q.register_summon(bee)
