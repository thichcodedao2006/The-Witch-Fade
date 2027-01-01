class_name QueenSpikeVolleySkill
extends QueenSkillBase

## Loạt gai bắn từ STING, dùng chung cho:
## - Đánh xa GĐ1: 3 lượt × 1 gai vàng, mỗi 0,5 s (báo hướng 0,14 s).
## - Chiêu 2 GĐ1 · Bắn gai độc: 3 lượt × 5 gai tím quạt 50°, đón đầu 0,5 s, tụ độc 0,25 s.
## - Đánh xa GĐ2: 1 lượt × 5 gai độc quạt 50°; mỗi lượt thứ pierce_every thêm 1 gai xuyên 22,5 m/s.
## - Chiêu 5 GĐ2 · Bão gai độc: 3 quạt 5 gai (lượt 2 lệch nửa khe) → nở 12 gai 360° 13,5 m/s, tầng Mạnh.
## Mỗi lượt: tụ sáng (charge_dur) → vạch báo (warn_time) → bắn lần lượt cách spike_interval → nghỉ wave_gap.

@export var spike_scene: PackedScene
@export var waves := 3
@export var spikes_per_wave := 1
@export var fan_deg := 0.0
## Lượt lẻ lệch nửa khe (Bão gai độc GĐ2). 0 = không lệch.
@export var odd_wave_offset_deg := 0.0
@export var lead_time := 0.0
@export var charge_dur := 0.0
@export var warn_time := 0.14
@export var spike_interval := 0.0
@export var wave_gap := 0.36
@export var spike_speed := 15.0
@export var spike_range := 22.0
@export var spike_size := 1.0
@export var warn_color := COL_HONEY

@export_group("Gai xuyên")
## Cứ lượt thứ N (đếm qua các lần cast) thêm 1 gai xuyên thẳng vào người chơi. 0 = tắt.
@export var pierce_every := 0
@export var pierce_speed := 22.5
@export var pierce_size := 1.3

@export_group("Nở gai 360°")
## Số gai nở vòng tròn sau lượt cuối. 0 = tắt.
@export var bloom_count := 0
@export var bloom_charge := 0.5
@export var bloom_speed := 13.5
@export var bloom_size := 1.2

func _run(_dir: Vector3, _target: Vector3) -> void:
	for w in waves:
		_face(_target_pos())
		_anim("spit")
		if charge_dur > 0.0:
			var glow := _charge(_sting_pos().y - q.global_position.y, QueenFx.color_kind(warn_color), charge_dur)
			if not await _wait(charge_dur):
				return
			if glow:
				glow.queue_free()

		var base := _dir_to(_lead(lead_time))
		var off := odd_wave_offset_deg if w % 2 == 1 else 0.0
		var dirs := _fan(base, spikes_per_wave, fan_deg, off)
		_fan_warn(dirs, warn_color, warn_time)
		if not await _wait(warn_time):
			return

		for i in dirs.size():
			_fire(spike_scene, dirs[i], spike_speed, data.get_power(_level), spike_range, spike_size)
			if spike_interval > 0.0 and i < dirs.size() - 1:
				if not await _wait(spike_interval):
					return
		if _next_volley_pierces():
			var pierce := _fire(spike_scene, _dir_to(_target_pos(), _sting_pos()), pierce_speed,
				data.get_power(_level), spike_range, pierce_size)
			if pierce:
				pierce.pierce = true
				var spr := spike_sprite(pierce)
				if spr:
					spr.play(&"spr_spike_pierce")
					spr.offset = QueenFx.OFFSETS[&"spr_spike_pierce"]
					pierce.visual.scale = Vector3.ONE
				if pierce is QueenSpike:
					(pierce as QueenSpike).set_trail_points(16)
				_sonic_trail(pierce)
				QueenFx.recoil(q.sprite, pierce.direction, 14.0)
				_shake(6.0)
				ScreenFX.kick(-_screen_dir(pierce.direction), 6.0)
				ScreenFX.flash(0.06, 0.15, Color(0.86, 0.67, 1.0))
		if not await _wait(wave_gap):
			return
	if bloom_count > 0 and not await _bloom():
		return
	_anim(q.anim_idle)

func _bloom() -> bool:
	_anim("enrage")
	var glow := _charge(_sting_pos().y - q.global_position.y, &"red", bloom_charge, 1.6)
	_charge_rumble(3.0, bloom_charge)
	var dirs: Array[Vector3] = []
	for i in bloom_count:
		dirs.append(_rot(Vector3.FORWARD, TAU * i / bloom_count))
	_fan_warn(dirs, warn_color, bloom_charge, 7.0)
	if not await _wait(bloom_charge):
		return false
	if glow:
		glow.queue_free()
	for d in dirs:
		_fire(spike_scene, d, bloom_speed, data.get_power(_level), spike_range, bloom_size)
	_juice(3)
	ScreenFX.flash(0.12, 0.3, Color(0.78, 0.55, 1.0))
	_shock(q.global_position, 2.5, &"poison")
	QueenFx.glow(world(), &"p_glow_soft", _sting_pos(), 0.3, 3.0, Color(0.7, 0.35, 1.0))
	return await _wait(0.3)

## Vòng sóng âm dọc đường bay gai xuyên (mỗi 34 px ≈ 1,4 m), xoay theo hướng bay.
func _sonic_trail(p: Projectile3D) -> void:
	var dir := p.direction
	var step := 34.0 * QueenFx.PX
	var t := 0.0
	var gen: int = (p as QueenSpike).pool_gen
	while is_instance_valid(p) and (p as QueenSpike).is_live(gen):
		await get_tree().physics_frame
		if not is_instance_valid(p) or not (p as QueenSpike).is_live(gen):
			return
		ScreenFX.rumble(2.5)
		t += get_physics_process_delta_time() * pierce_speed
		if t >= step:
			t = 0.0
			var s := QueenFx.make(&"fx_pierce_sonic", false, false)
			world().add_child(s)
			s.global_position = p.global_position
			Orient.face_screen(s, p.global_position, dir, 0.2, false, Vector3.ONE)
			s.play(&"fx_pierce_sonic")
			s.animation_finished.connect(s.queue_free)

## Đếm lượt bắn trên boss (qua nhiều lần cast) để biết lượt này có gai xuyên không.
func _next_volley_pierces() -> bool:
	if pierce_every <= 0:
		return false
	var key := StringName("volley_" + str(data.id).replace("-", "_"))
	var n: int = q.get_meta(key, 0) + 1
	q.set_meta(key, n)
	return n % pierce_every == 0
