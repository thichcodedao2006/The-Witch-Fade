class_name StagSolarTrackSkill
extends StagSolarBeamSkill

## GĐ2 · Tia Thái Dương Truy Vết (solarTrack của artifact): như Tia Thái Dương GĐ1 (tụ 1,2 s, vạch báo
## bám theo người chơi tới aim_ratio rồi khóa), nhưng tia kéo dài fire_time giây và trong lúc bắn vẫn
## xoay theo người chơi, tối đa turn_rate rad/giây: phải chạy vòng quanh boss để né.

@export var turn_rate := 0.6
## Rung màn hình lúc tia bắn ra, và rung nhẹ mỗi 0,1 s trong lúc bắn (GĐ3 Truy Kích: 5 và 1,5).
@export var fire_shake := 4.0
@export var hold_shake := 0.0
## Hiệu ứng kèm mỗi lần trúng tia (GĐ3 Truy Kích: Độc).
@export var beam_statuses: Array[StatusData] = []

func _init() -> void:
	charge_dur = 1.2
	fire_time = 2.0
	width = 1.1
	tick = 0.8

func _run(_dir: Vector3, _target: Vector3) -> void:
	_face(_target_pos())
	_anim("shockwave")
	var d := _dir_to(_target_pos())
	var L := _m(length)
	var W := _m(width)
	var head := _head(d)
	var tele := StagBeam.tele(world(), TELE_RING_COLORS[clampi(_phase(), 0, 2)], s.vfx_pixel_size)
	_spawned.append(tele)
	tele.set_points(head, _beam_end(d, L))
	tele.set_alpha(0.35)
	var charge := _fx("CHARGE", head, charge_scale, false, charge_dur, true)
	if charge:
		charge.no_depth_test = true
	var charge_sfx := _sfx_follow(&"stag_energy_charge")
	var t := 0.0
	while t < charge_dur:
		if t < charge_dur * aim_ratio:
			d = _dir_to(_target_pos())
			s.face_direction(d)
			head = _head(d)
			if charge:
				charge.global_position = head
		if is_instance_valid(tele):
			tele.set_points(head, _beam_end(d, L))
			tele.set_alpha(0.35 + 0.5 * t / charge_dur)
		await get_tree().physics_frame
		if not _ok():
			return
		t += get_physics_process_delta_time()
	if is_instance_valid(tele):
		tele.queue_free()

	_anim("beam")
	_sfx_stop(charge_sfx, 0.1)
	AudioManager.play_follow(&"stag_beam_start", s)
	var loop_sfx := _sfx_follow(&"stag_beam_loop", true)
	_shake(fire_shake)
	var shake_t := 0.0
	var beam := StagBeam.beam(world(), _phase(), s.vfx_pixel_size)
	_spawned.append(beam)
	beam.w_m = width
	beam.set_points(head, _beam_end(d, L))
	var tk := 0.0
	t = 0.0
	while t < fire_time:
		var dt := get_physics_process_delta_time()
		# Xoay theo người chơi có giới hạn tốc độ (artifact: clamp(d, -.6·dt, .6·dt)).
		var want := _dir_to(_target_pos())
		var turn := clampf(d.signed_angle_to(want, Vector3.UP), -turn_rate * dt, turn_rate * dt)
		if absf(turn) > 0.0001:
			d = _rot(d, turn)
			s.face_direction(d)
			head = _head(d)
		if is_instance_valid(beam):
			beam.set_points(head, _beam_end(d, L))
		tk -= dt
		if tk <= 0.0 and _player_in_beam(d, L, W):
			tk = tick
			_blast(_closest_on_beam(d, L), W * 0.5 + 0.3, data.get_power(_level), 0.0, beam_statuses)
		if hold_shake > 0.0:
			shake_t -= dt
			if shake_t <= 0.0:
				shake_t = 0.1
				_shake(hold_shake)
		await get_tree().physics_frame
		if not _ok():
			return
		t += dt
	if is_instance_valid(beam):
		beam.queue_free()
	_sfx_stop(loop_sfx, 0.25)
	await _wait(after_wait)
