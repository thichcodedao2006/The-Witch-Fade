class_name StagCorePulseSkill
extends WoodStagSkillBase

## GĐ2 · Mạch Năng Lượng Nổ (corePulse của artifact): anim shockwave, ngực đập sáng pulse_count lần.
## Mỗi lần: tụ sáng beat_glow giây ở ngực, rung, nổ năng lượng (ART-BURSTE) trước ngực và bắn một vòng sóng
## từ chân boss lan ra tới ring_max_r. Các vòng đầu nhanh (fast_speed), vòng cuối chậm (slow_speed) để bắt
## người lướt sớm. Người chơi cách vành sóng dưới ring_half_width thì trúng (mỗi vòng trúng 1 lần), lướt
## xuyên qua để né. Khoảng cách / tốc độ theo mét của artifact (đổi qua _m()). Sát thương = power của tres.

@export var pulse_count := 3
@export var beat_glow := 0.4
@export var beat_gap := 0.25
@export var fast_speed := 6.5
@export var slow_speed := 4.2
@export var ring_max_r := 8.0
@export var ring_half_width := 0.4
@export var burst_scale := 1.0
@export var shake_amount := 3.0
@export var after_wait := 0.6

func _run(_dir: Vector3, _target: Vector3) -> void:
	_face(_target_pos())
	_anim("shockwave")
	for i in pulse_count:
		var glow := _fx_follow_point("ART-CHESTGLOW", &"crown", 1.0, beat_glow)
		if glow:
			glow.no_depth_test = true
		if not await _wait(beat_glow):
			return
		_shake(shake_amount)
		var be := _fx("ART-BURSTE", _crown_pos(), burst_scale)
		if be:
			be.no_depth_test = true
			be.render_priority = 1
		_ring_wave(fast_speed if i < pulse_count - 1 else slow_speed)
		if not await _wait(beat_gap):
			return
	await _wait(after_wait)

## Vòng sóng lan từ chân boss: hình StagWaveRing + kiểm tra trúng theo bán kính. Chạy độc lập với chiêu.
func _ring_wave(speed: float) -> void:
	var center := _ground(s.global_position)
	var phase := _phase()
	StagWaveRing.spawn(world(), center, phase, speed, ring_max_r, _m(1.0))
	AudioManager.play_at(&"stag_energy_release", center)
	var r := 0.0
	while r <= ring_max_r:
		await get_tree().physics_frame
		if _cancelled or not is_instance_valid(s) or (s.health and s.health.is_dead):
			return
		r += speed * get_physics_process_delta_time()
		var player := _target_node()
		if player == null:
			continue
		var d := _flat_dist(player.global_position, center)
		if absf(d - _m(r)) < _m(ring_half_width):
			if _blast(player.global_position, 0.4, data.get_power(_level)) > 0:
				return
