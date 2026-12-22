class_name StagSolarBeamSkill
extends WoodStagSkillBase

## GĐ1 · Tia Thái Dương (theo solar() / beam() của artifact): tụ ánh sáng giữa hai gạc charge_dur giây,
## vạch báo là một đường nét đứt chạy từ đỉnh đầu tới điểm cuối tia, bám theo người chơi tới aim_ratio
## thời gian tụ rồi khóa hướng; sau đó bắn tia fire_time giây. Điểm bắn cố định ở đỉnh đầu theo tư thế
## giữ của anim "beam" (không nhảy theo từng frame). Hình tia vẽ bằng StagBeam (shader theo MHV.beam).
## Tia dài length, rộng width (mét artifact); người chơi trong dải mỗi tick giây nhận power (SkillData).

@export var charge_dur := 1.5
@export var aim_ratio := 0.7
@export var fire_time := 1.0
@export var length := 12.0
@export var width := 1.2
@export var tick := 0.2
@export var charge_scale := 1.6
## Điểm cuối tia nâng lên khỏi mặt đất (px artifact, artifact: 30).
@export var end_raise_px := 30.0
@export var after_wait := 0.1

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
	_shake(4.0)
	var beam := StagBeam.beam(world(), _phase(), s.vfx_pixel_size)
	_spawned.append(beam)
	beam.w_m = width
	beam.set_points(head, _beam_end(d, L))
	var tk := 0.0
	t = 0.0
	while t < fire_time:
		tk -= get_physics_process_delta_time()
		if tk <= 0.0 and _player_in_beam(d, L, W):
			tk = tick
			_blast(_closest_on_beam(d, L), W * 0.5 + 0.3, data.get_power(_level))
		await get_tree().physics_frame
		if not _ok():
			return
		t += get_physics_process_delta_time()
	if is_instance_valid(beam):
		beam.queue_free()
	_sfx_stop(loop_sfx, 0.25)
	await _wait(after_wait)

## Đỉnh đầu (giữa hai gạc) ở tư thế giữ của anim "beam", theo hướng quay mặt về d.
func _head(d: Vector3) -> Vector3:
	var dir_name := BaseCharacter.direction_to(s.global_position, s.global_position + d)
	return s.emit_point_pose(&"crown", "beam", dir_name)

## Điểm cuối tia: length phía trước chân boss, nâng end_raise_px như artifact (gy - 30).
func _beam_end(d: Vector3, L: float) -> Vector3:
	return _ground(s.global_position) + d * L + Vector3.UP * end_raise_px * 1.2 * s.vfx_pixel_size

func _player_in_beam(d: Vector3, L: float, W: float) -> bool:
	if not s.has_valid_target():
		return false
	var p := _target_pos() - s.global_position
	var along := clampf(p.x * d.x + p.z * d.z, 0.0, L)
	var side := Vector2(p.x - d.x * along, p.z - d.z * along).length()
	return side < W * 0.5 + 0.3

func _closest_on_beam(d: Vector3, L: float) -> Vector3:
	var p := _target_pos() - s.global_position
	var along := clampf(p.x * d.x + p.z * d.z, 0.0, L)
	return s.global_position + d * along
