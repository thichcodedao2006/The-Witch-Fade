class_name BoarChargeSkill
extends SkillInstance

## BOAR-01 · Húc mạnh của Lợn cây: cúi đầu cào đất lấy đà (charge_windup + paw_dust),
## rồi lao thẳng theo hướng đã khóa (charge + trail). Trúng người chơi: va chạm (impact), dừng lao.
## Dừng sớm khi đụng tường / mép vực, bị đánh khựng, bị choáng hoặc chết.
## Sát thương / đẩy lùi lấy từ SkillData; vùng húc là Direction/ChargeHitArea3D của Boar.
## EnemyAttack của đòn này: windup = 0 (gồng nằm trong skill), recover >= windup + max_distance / speed.
##
## VFX: paw_dust và trail là anim LẶP (không tự hết) → mỗi thứ chỉ 1 sprite, skill tự xóa khi xong.
## trail là MỘT vệt nằm phẳng trên đất, kéo giãn từ điểm bắt đầu lao tới chân lợn.

@export var windup := 0.6
@export var speed := 11.0
@export var max_distance := 9.0
@export var vfx_frames: SpriteFrames
@export var vfx_pixel_size := 0.03125
## Nâng VFX khỏi mặt đất chừng này (mét) để mép dưới không cắm xuống đất.
@export var ground_lift := 0.05
## Vệt bụi mờ dần chừng này giây sau khi lao xong rồi mới xóa.
@export var fade_time := 0.3
## Vệt trail phẳng trên đất khi lao (kiểu cũ). Tắt: chỉ dùng bụi bốc lên.
@export var show_trail := false

@export_group("Trúng đòn")
## Dừng hình (giây thật) khi húc trúng. 0 = tắt.
@export var hit_stop := 0.09
## Rung màn hình khi húc trúng (thang ScreenFX.shake: 3 nhẹ · 6 vừa · 11 mạnh).
@export var hit_shake := 6.0
## Hiệu ứng va chạm đặt giữa mõm lợn và tâm người trúng, cách mõm tối đa chừng này mét.
@export var impact_max_from_snout := 0.6
## Độ cao điểm va chạm so với chân lợn (mét).
@export var impact_height := 0.9
@export var impact_scale := 1.4

@export_group("Bụi bốc lên")
## Hạt bụi (GPUParticles3D one-shot, như bụi bước chân). Trống = không có bụi.
@export var dust_scene: PackedScene = preload("res://scenes/effects/dust_puff.tscn")
## Lúc lấy đà: cứ chừng này giây cào đất tung một đám bụi sau chân.
@export var windup_dust_interval := 0.12
@export var windup_dust_size := 1.5
## Lúc bật đi: một đám bụi lớn ở chỗ xuất phát.
@export var launch_dust_size := 2.6
## Lúc đang lao: cứ chừng này giây một đám bụi nhỏ sau chân. 0 = tắt.
@export var run_dust_interval := 0.09
@export var run_dust_size := 1.1

func _execute(level: int, dir: Vector3, _target: Vector3) -> void:
	var boar := caster as Boar
	if boar == null:
		push_warning("%s: người dùng không phải Boar" % data.id)
		return
	var flat := Vector3(dir.x, 0.0, dir.z).normalized()
	if flat == Vector3.ZERO:
		flat = boar.forward()

	# Lấy đà: cúi đầu, cào đất (1 đám bụi dưới chân trước)
	boar.face_direction(flat, true)
	boar.play_anim("charge_windup")
	boar.replay_animation()
	var dust := _ground_sprite(&"paw_dust", boar.global_position + flat * 0.6)
	_flip_to(dust, flat)
	var ok := await _wait_dust(boar, windup, flat)
	_fade_out(dust)
	if not ok:
		return

	# Lao: 1 vệt bụi kéo dài từ điểm xuất phát theo chân lợn
	var area := boar.charge_hit_area
	if area:
		_setup_area(area, level)
	boar.begin_charge(flat * speed)
	boar.play_anim("charge")
	var start := boar.global_position
	_dust(start - flat * 0.4, launch_dust_size, 1.0)
	var trail: AnimatedSprite3D = null
	if show_trail:
		trail = _sprite(&"trail", start, false)
		if trail:
			trail.sorting_offset = -0.5      # nằm dưới thân lợn
	var travelled := 0.0
	var stuck := 0.0
	var prev := boar.global_position
	var run_dust_left := run_dust_interval
	while travelled < max_distance:
		_stretch_trail(trail, start, boar.global_position, flat)
		if run_dust_interval > 0.0:
			run_dust_left -= get_physics_process_delta_time()
			if run_dust_left <= 0.0:
				run_dust_left = run_dust_interval
				_dust(boar.global_position - flat * 0.8, run_dust_size, 0.6)
		var hit_pos := _hit_now(area)
		if hit_pos != Vector3.INF:
			_impact(boar, hit_pos, flat)
			break
		if boar.is_path_blocked() and travelled > 0.2:
			break
		if not await _step(boar):
			break
		var step := boar.global_position - prev
		step.y = 0.0
		prev = boar.global_position
		travelled += step.length()
		# Đang lao mà gần như không nhích (tì vào cây / tường) hoặc ra quá xa nhà: dừng húc
		var dt := get_physics_process_delta_time()
		stuck = stuck + dt if step.length() < speed * dt * 0.25 else 0.0
		if stuck > 0.1 or boar.is_too_far_from_home():
			break
	_fade_out(trail)
	if is_instance_valid(boar) and boar.is_charging():
		boar.end_charge()
		boar.play_anim(boar.anim_idle)

## Chờ seconds giây vật lý. false: đòn bị cắt.
func _wait(boar: Boar, seconds: float) -> bool:
	var t := 0.0
	while t < seconds:
		if not await _step(boar):
			return false
		t += get_physics_process_delta_time()
	return true

## Gây đòn lên mọi vùng nhận đòn đang chạm. Trả về vị trí vùng trúng đầu tiên, INF nếu không trúng.
func _hit_now(area: HitArea3D) -> Vector3:
	if area == null:
		return Vector3.INF
	var pos := Vector3.INF
	for a in area.get_overlapping_areas():
		var target_pos := (a as Node3D).global_position
		if area.hit(a) and pos == Vector3.INF:
			pos = target_pos
	return pos

## Húc trúng: hiệu ứng va chạm ngay trước mõm (phía người trúng), vẽ đè lên mọi thứ, dừng hình + rung.
func _impact(boar: Boar, target_pos: Vector3, flat: Vector3) -> void:
	var snout := boar.global_position + flat * 1.1
	var to := target_pos - snout
	to.y = 0.0
	var p := snout + to.limit_length(impact_max_from_snout)
	p.y = boar.global_position.y + impact_height
	var hit := _sprite(&"impact", p, true)
	if hit:
		_flip_to(hit, flat)
		hit.scale = Vector3.ONE * impact_scale
		Vfx.draw_on_top(hit)
		hit.animation_finished.connect(hit.queue_free)
	_dust(snout, launch_dust_size * 0.8, 1.0)
	if hit_shake > 0.0:
		ScreenFX.shake(hit_shake)
	if hit_stop > 0.0:
		ScreenFX.hitstop(hit_stop)

## Như _wait nhưng trong lúc chờ lợn cào đất: tung bụi sau chân theo nhịp windup_dust_interval.
func _wait_dust(boar: Boar, seconds: float, flat: Vector3) -> bool:
	var t := 0.0
	var next := 0.0
	var side := boar.global_basis.x if flat == Vector3.ZERO else Vector3.UP.cross(flat).normalized()
	while t < seconds:
		if t >= next and windup_dust_interval > 0.0:
			next += windup_dust_interval
			# Bụi tung ra phía sau chân, lệch trái / phải ngẫu nhiên, càng gần lúc lao càng to
			var k := t / maxf(seconds, 0.01)
			var pos := boar.global_position - flat * randf_range(0.5, 0.9) + side * randf_range(-0.5, 0.5)
			_dust(pos, windup_dust_size * lerpf(0.8, 1.2, k), lerpf(0.5, 1.0, k))
		if not await _step(boar):
			return false
		t += get_physics_process_delta_time()
	return true

## Một đám bụi bốc lên (lấy từ PoolManager, tự trả khi xong).
func _dust(pos: Vector3, size: float, amount := 1.0) -> void:
	if dust_scene == null:
		return
	var puff := PoolManager.acquire(dust_scene, get_tree().current_scene, pos + Vector3.UP * ground_lift) as GPUParticles3D
	if puff == null:
		return
	puff.scale = Vector3.ONE * size
	puff.speed_scale = 1.0
	puff.amount_ratio = clampf(amount, 0.05, 1.0)
	puff.one_shot = true
	PoolManager.release_on(puff, &"finished")
	puff.restart()

## Chờ 1 frame vật lý. false: đòn bị cắt (khựng, choáng, chết) → đã dừng lao.
func _step(boar: Boar) -> bool:
	await get_tree().physics_frame
	if not is_instance_valid(boar):
		return false
	if boar.is_attacking() and not boar.is_stunned():
		return true
	boar.end_charge()
	return false

func _setup_area(area: HitArea3D, level: int) -> void:
	area.auto_hit_on_enter = false
	area.collision_layer = 0
	area.collision_mask = caster.target_hurt_mask
	area.power = data.get_power(level)
	area.element = data.element
	area.knockback_force = data.get_knockback(level)
	area.knockup_force = data.get_knockup(level)
	area.can_trigger_reaction = false
	area.source = caster
	area.skill_id = data.id

# =================== VFX ===================

func _sprite(anim: StringName, pos: Vector3, billboard: bool) -> AnimatedSprite3D:
	if vfx_frames == null:
		return null
	return Vfx.spawn(world(), vfx_frames, anim, pos, vfx_pixel_size, Vector2.ZERO, billboard)

## Billboard đứng trên đất: mép dưới frame đặt ở pos (không lún xuống đất).
func _ground_sprite(anim: StringName, pos: Vector3) -> AnimatedSprite3D:
	var s := _sprite(anim, pos + Vector3.UP * ground_lift, true)
	if s:
		s.offset.y = vfx_frames.get_frame_texture(anim, 0).get_height() * 0.5
	return s

## Sheet vẽ hướng sang PHẢI: billboard thì lật theo hướng trên màn hình.
func _flip_to(s: AnimatedSprite3D, dir: Vector3) -> void:
	if s == null:
		return
	var cam := s.get_viewport().get_camera_3d()
	s.flip_h = cam != null and dir.dot(cam.global_basis.x) < 0.0

## Vệt bụi nằm PHẲNG trên mặt đất, phủ đúng đoạn from → to: đầu vệt (mép phải của sheet) ở chân lợn.
func _stretch_trail(s: AnimatedSprite3D, from: Vector3, to: Vector3, dir: Vector3) -> void:
	if not is_instance_valid(s):
		return
	var tex_w := float(vfx_frames.get_frame_texture(&"trail", 0).get_width()) * vfx_pixel_size
	var d := to - from
	d.y = 0.0
	var len_w := maxf(d.length(), 0.05 * tex_w)
	# x = hướng lao, z = lên trời → mặt phẳng sprite (XY) nằm sát đất
	s.global_basis = Basis(dir, Vector3.UP.cross(dir), Vector3.UP)
	s.scale = Vector3(len_w / tex_w, 1.0, 1.0)
	s.global_position = to - dir * len_w * 0.5 + Vector3.UP * ground_lift

func _fade_out(s: AnimatedSprite3D) -> void:
	if not is_instance_valid(s):
		return
	var tw := s.create_tween()
	tw.tween_property(s, "modulate:a", 0.0, fade_time)
	tw.tween_callback(s.queue_free)
