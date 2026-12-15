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

func _execute(level: int, dir: Vector3, _target: Vector3) -> void:
	var boar := caster as Boar
	if boar == null:
		push_warning("%s: người dùng không phải Boar" % data.id)
		return
	var flat := Vector3(dir.x, 0.0, dir.z).normalized()
	if flat == Vector3.ZERO:
		flat = boar.forward()

	# Lấy đà: cúi đầu, cào đất (1 đám bụi dưới chân trước)
	boar.face_direction(flat)
	boar.play_anim("charge_windup")
	boar.replay_animation()
	var dust := _ground_sprite(&"paw_dust", boar.global_position + flat * 0.6)
	_flip_to(dust, flat)
	var ok := await _wait(boar, windup)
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
	var trail := _sprite(&"trail", start, false)
	if trail:
		trail.sorting_offset = -0.5          # nằm dưới thân lợn
	var travelled := 0.0
	var prev := boar.global_position
	while travelled < max_distance:
		_stretch_trail(trail, start, boar.global_position, flat)
		if area and area.hit_once() > 0:
			var hit := _ground_sprite(&"impact", boar.global_position + flat * 1.2)
			_flip_to(hit, flat)
			if hit:
				hit.animation_finished.connect(hit.queue_free)
			break
		if boar.is_path_blocked() and travelled > 0.2:
			break
		if not await _step(boar):
			break
		var step := boar.global_position - prev
		step.y = 0.0
		prev = boar.global_position
		travelled += step.length()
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
