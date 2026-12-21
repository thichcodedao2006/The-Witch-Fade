class_name StagSeedGunSkill
extends WoodStagSkillBase

## GĐ2 · Súng Máy Hạt (đòn thường tầm trung, seedGun của artifact): diễn anim beam, sau windup_time
## xả hạt liên tục trong fire_time giây từ miệng, mỗi fire_interval giây một hạt. Nòng bám theo người
## chơi có độ trễ: mỗi phát chỉ xoay tối đa turn_step rad về phía người chơi (chạy ngang để né).
## gun_count = 2: hai nòng lệch ±gun_offset rad (bản artifact dùng ở GĐ sau).
## Tốc độ / tầm theo mét của artifact (đổi qua _m()). Sát thương mỗi hạt = power của tres.

@export var windup_time := 0.3
@export var fire_time := 1.6
@export var fire_interval := 0.08
@export var turn_step := 0.12
@export var gun_count := 1
@export var gun_offset := 0.7
@export var seed_speed := 11.0
@export var seed_life := 1.0
## Cỡ hạt ART-GUNSEED (đã vẽ sẵn cỡ artifact) và bề rộng vệt bay (px artifact, artifact: 5).
@export var seed_scale := 1.0
@export var trail_width_px := 5.0
@export var after_wait := 0.3

func _run(_dir: Vector3, _target: Vector3) -> void:
	_face(_target_pos())
	_anim("beam")
	if not await _wait(windup_time):
		return
	var base := _dir_to(_target_pos())
	var guns: Array[Vector3] = []
	if gun_count >= 2:
		guns.append(_rot(base, gun_offset))
		guns.append(_rot(base, -gun_offset))
	else:
		guns.append(base)
	var left := fire_time
	var none: Array[StatusData] = []
	while left > 0.0:
		var want := _dir_to(_target_pos())
		AudioManager.play_at(&"stag_bullet", _mouth_pos())   # 1 tiếng mỗi loạt (2 nòng vẫn 1 tiếng)
		for i in guns.size():
			var turn := clampf(guns[i].signed_angle_to(want, Vector3.UP), -turn_step, turn_step)
			guns[i] = _rot(guns[i], turn)
			var p := _shoot("ART-GUNSEED", &"mouth", guns[i], seed_speed, seed_speed * seed_life,
				data.get_power(_level), seed_scale, false, none)
			if p and p.sprite:
				var tr := StagSeedTrail.follow(world(), p.sprite, _phase(), s.vfx_pixel_size)
				if tr:
					tr.width_px = trail_width_px
		_face(_target_pos())
		if not await _wait(fire_interval):
			return
		left -= fire_interval
	await _wait(after_wait)
