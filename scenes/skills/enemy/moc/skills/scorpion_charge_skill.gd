class_name ScorpionChargeSkill
extends ScorpionClawSkill

## SCORP-04 · Húc càng: vạch báo bám theo người chơi, chốt hướng (nháy trắng) lock_time giây trước khi lao, rồi
## lao xuyên qua distance mét, trúng ai trên đường thì gây đòn một lần. Đang nổi điên: quay đầu húc lần nữa.
## Vùng húc là Direction/ChargeHitArea3D của Scorpion. Bị khựng / choáng / chết: dừng ngay.
## EnemyAttack: windup = 0, recover >= (windup + distance / speed) × số lần húc + thời gian khựng muốn có.

const LANE_COLOR := Color(1.0, 0.16, 0.16)
const GHOST_TINT := Color(0.55, 0.45, 0.5)

@export var marker_scene: PackedScene
@export var dust_scene: PackedScene = preload("res://scenes/effects/dust_puff.tscn")
@export var windup := 0.45
## Lấy đà cho lần húc thứ hai (lúc nổi điên).
@export var turn_windup := 0.55
@export var lock_time := 0.3
@export var speed := 22.0
@export var enraged_speed_mult := 1.15
@export var distance := 8.0
@export var lane_width := 1.5

@export_group("Cảm giác")
@export var hit_stop := 0.07
@export var hit_shake := 6.0
## Cứ chừng này giây để lại một bóng mờ khi lao. 0 = tắt.
@export var ghost_interval := 0.04
@export var ghost_life := 0.14

func _execute(level: int, _dir: Vector3, _target: Vector3) -> void:
	var e := caster as Scorpion
	if e == null or e.charge_hit_area == null:
		push_warning("%s: người dùng không phải Scorpion hoặc thiếu ChargeHitArea3D" % data.id)
		return
	var leads := e.use_charge_order()
	var ok := await _charge(e, level, windup, leads)
	if ok and e.is_enraged():
		ok = await _charge(e, level, turn_windup, leads)
	if not ok:
		return
	_play(e, "claw")
	if await _wait(e, e.get_animation_length("claw")):
		e.play_anim(e.anim_idle)

## Một lần húc. false: đòn bị cắt.
func _charge(e: Scorpion, level: int, seconds: float, leads: bool) -> bool:
	var v := speed * (enraged_speed_mult if e.is_enraged() else 1.0)
	var dir := _aim(e, v, seconds, leads)
	var lane := marker_scene.instantiate() as QueenGroundMarker
	world().add_child(lane)
	var mat := lane.material_override as ShaderMaterial
	_play(e, "charge_windup")
	var t := 0.0
	while t < seconds:
		var locked := t >= seconds - lock_time
		if not locked:
			dir = _aim(e, v, seconds - t, leads)
			e.face_direction(dir)
		lane.line(e.global_position, dir, distance, lane_width, LANE_COLOR, 0.0)
		mat.set_shader_parameter(&"progress", t / seconds)
		mat.set_shader_parameter(&"flash", 1.0 if locked and int(t / 0.05) % 2 == 0 else 0.0)
		if not await _wait(e, 0.0001):
			lane.queue_free()
			return false
		t += get_physics_process_delta_time()
	lane.queue_free()
	return await _dash(e, level, dir * v)

func _dash(e: Scorpion, level: int, vel: Vector3) -> bool:
	_setup_area(e.charge_hit_area, level)
	_play(e, "charge")
	e.begin_drive(vel)
	_dust(e.global_position)
	var travelled := 0.0
	var ghost_left := 0.0
	var hit := false
	var prev := e.global_position
	while travelled < distance:
		if not hit:
			hit = _hit_now(e, vel.normalized())
		if e.is_path_blocked() and travelled > 0.2:
			break
		if not await _wait(e, 0.0001):
			if is_instance_valid(e):
				e.end_drive()
			return false
		var dt := get_physics_process_delta_time()
		var step := e.global_position - prev
		step.y = 0.0
		prev = e.global_position
		travelled += step.length()
		if step.length() < vel.length() * dt * 0.25:
			break                                  # tì vào cây / tường / mép vực
		ghost_left -= dt
		if ghost_interval > 0.0 and ghost_left <= 0.0:
			ghost_left = ghost_interval
			_ghost(e)
	e.end_drive()
	return true

## Hướng tới mục tiêu. leads: nhắm chỗ mục tiêu sẽ chạy tới lúc cú húc chạm.
func _aim(e: Scorpion, v: float, time_left: float, leads: bool) -> Vector3:
	if not e.has_valid_target():
		return e.forward()
	var point := e.target.global_position
	var body := e.target as CharacterBody3D
	if leads and body:
		point += Vector3(body.velocity.x, 0.0, body.velocity.z) * (time_left + e.distance_to_target() / v)
	var to := point - e.global_position
	to.y = 0.0
	return to.normalized() if to.length() > 0.01 else e.forward()

func _setup_area(area: HitArea3D, level: int) -> void:
	area.collision_mask = caster.target_hurt_mask
	area.power = data.get_power(level)
	area.element = data.element
	area.knockback_force = data.get_knockback(level)
	area.can_trigger_reaction = false
	area.source = caster
	area.skill_id = data.id

func _hit_now(e: Scorpion, dir: Vector3) -> bool:
	var any := false
	for a in e.charge_hit_area.get_overlapping_areas():
		any = e.charge_hit_area.hit(a) or any
	if any:
		var s := Vfx.spawn_once(world(), vfx_frames, vfx_anim,
			e.global_position + dir * reach + Vector3.UP * hit_height, vfx_pixel_size, Vector2(-16, 0), false)
		Vfx.orient_to_screen(s, dir)
		s.no_depth_test = true
		s.render_priority = 1
		ScreenFX.shake(hit_shake)
		ScreenFX.hitstop(hit_stop)
	return any

func _ghost(e: Scorpion) -> void:
	var g := e.sprite.duplicate(0) as Sprite3D
	g.modulate = GHOST_TINT
	add_to_world(g, e.sprite.global_position)
	g.create_tween().tween_callback(g.queue_free).set_delay(ghost_life)

func _dust(pos: Vector3) -> void:
	if dust_scene == null:
		return
	var puff := PoolManager.acquire(dust_scene, get_tree().current_scene, pos + Vector3.UP * 0.05) as GPUParticles3D
	if puff == null:
		return
	puff.scale = Vector3.ONE * 2.2
	puff.speed_scale = 1.0
	puff.amount_ratio = 1.0
	puff.one_shot = true
	PoolManager.release_on(puff, &"finished")
	puff.restart()
