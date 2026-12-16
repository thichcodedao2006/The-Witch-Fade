class_name QueenMeteorSkill
extends QueenSkillBase

## Chiêu 3 GĐ2 · Thiên thạch mật ong:
## 1. 40 thiên thạch nhỏ (r 1,5 m, báo 1 s) rơi rải khắp đấu trường, rồi 2 quả đón đầu người chơi.
## 2. Thiên thạch hoàng gia (r 3 m, báo 1,7 s): tầng Mạnh + 8 mảnh văng (3,6–6 m, r 1,2 m)
##    + vũng mật (bán kính = SkillData.area_size, 4,5 s) làm chậm 50% (status puddle_status).
## Sát thương vùng hoàng gia = cú chạm của vũng mật (power đầy đủ), không nổ thêm để khỏi trúng 2 lần.

@export var orb_scene: PackedScene
@export var puddle_scene: PackedScene
@export var puddle_status: StatusData
@export var burst_frames: SpriteFrames
@export var drop_height := 12.0

@export_group("Mưa thiên thạch")
@export var meteor_count := 40
@export var meteor_interval := 0.1
@export var arena_radius := 12.0
@export var meteor_radius := 1.5
@export var meteor_warn := 1.0
@export var meteor_power_ratio := 0.45
@export var led_count := 2
@export var led_lead := 1.0
@export var led_gap := 0.35

@export_group("Thiên thạch hoàng gia")
@export var royal_radius := 3.0
@export var royal_warn := 1.7
@export var shard_count := 8
@export var shard_dist_min := 3.6
@export var shard_dist_max := 6.0
@export var shard_radius := 1.2
@export var shard_warn := 0.6
@export var shard_power_ratio := 0.4
@export var puddle_duration := 4.5

func _run(_dir: Vector3, _target: Vector3) -> void:
	_face(_target_pos())
	_anim("summon")
	var glow := _charge(sting_height + 2.0, &"honey", 1.0, 1.6)
	_charge_rumble(2.0, 1.0)
	# Rung nền suốt cơn mưa: 2,2 trong 2 s đầu, 3,4 tới hết 6 s.
	var rain := create_tween()
	rain.tween_method(func(_k: float) -> void: ScreenFX.rumble(2.2), 0.0, 1.0, 2.0)
	rain.tween_method(func(_k: float) -> void: ScreenFX.rumble(3.4), 0.0, 1.0, 4.0)
	var power := data.get_power(_level)
	for i in meteor_count:
		var a := randf() * TAU
		var r := sqrt(randf()) * arena_radius
		_drop(q.home_position + Vector3(cos(a), 0.0, sin(a)) * r, meteor_radius, meteor_warn,
			power * meteor_power_ratio, 1)
		if not await _wait(meteor_interval):
			return
	for i in led_count:
		_drop(_lead(led_lead), meteor_radius, meteor_warn, power * meteor_power_ratio, 1)
		if not await _wait(led_gap):
			return
	if not await _wait(meteor_warn):
		return

	_anim("enrage")
	ScreenFX.dim_world(0.3, 0.3)
	var royal := _on_ground(_lead(led_lead))
	_drop(royal, royal_radius, royal_warn, power, 3)
	if not await _wait(royal_warn):
		ScreenFX.undim(0.2)
		return
	ScreenFX.undim(0.3)
	if glow:
		glow.queue_free()
	await _wait(shard_warn + 0.4)
	_anim(q.anim_idle)

## Thả 1 quả: vòng báo + quả rơi thẳng từ trên cao, chạm đất đúng lúc vòng báo đầy.
func _drop(center: Vector3, radius: float, warn: float, power: float, tier: int) -> void:
	center = _on_ground(center)
	_circle(center, radius, COL_HONEY if tier < 3 else COL_ORANGE, warn)
	if tier >= 3:
		var over := _ground_fx(&"fx_royal_telegraph", center, radius, warn, 0.1)
		if over:
			_spawned.append(over)
		# Rung tăng dần (2 → 11) tới lúc chạm.
		create_tween().tween_method(func(k: float) -> void: ScreenFX.rumble(2.0 + 9.0 * k * k),
			0.0, 1.0, warn)
	var orb := orb_scene.instantiate() as ThrowArc if orb_scene else null
	if orb == null:
		return
	orb.min_flight_time = warn
	orb.max_flight_time = warn
	orb.arc_height = 0.0
	# Rơi chéo: lệch ngang rồi lao xuống đúng tâm khi hết cảnh báo.
	var from := center + Vector3.UP * drop_height + Vector3(drop_height * 0.45, 0.0, 0.0)
	add_to_world(orb, from)
	var body := orb.body as AnimatedSprite3D
	if body:
		body.sprite_frames = QueenFx.FRAMES
		body.pixel_size = QueenFx.PX
		body.offset = Vector2.ZERO
		body.scale = Vector3.ONE
		body.play(&"spr_meteor_royal" if tier >= 3 else &"spr_meteor")
		var tail := QueenFx.make(&"fx_meteor_tail", false, false)
		body.add_child(tail)
		tail.play(&"fx_meteor_tail")
		tail.scale = Vector3.ONE * (1.6 if tier >= 3 else 1.0)
		Orient.face_screen(tail, body.global_position, from - center, 0.0, false, tail.scale)
		if tier >= 3:
			tail.scale *= 1.75
			var halo := QueenFx.glow(body, &"p_glow_soft", body.global_position, 0.0, 4.5, Color(1.0, 0.55, 0.15))
			if halo:
				halo.position = Vector3.ZERO
			var smoke := QueenFx.burst(body, &"p_smoke_puff", body.global_position, 14, 0.8, 0.8, 0.5, 2.5,
				Color(0.15, 0.1, 0.08, 0.8), 30.0, Vector3.UP, true, 2.0, warn * 0.7)
			if smoke:
				smoke.position = Vector3.ZERO
	if not _on_screen(center):
		QueenFx.edge_arrow(world(), center, warn)
	# Bóng đặc ở tâm điểm rơi, to và đậm dần tới lúc chạm.
	var shadow := QueenFx.blob_shadow(world(), radius * 0.6, false, 0.1)
	if shadow:
		shadow.global_position = center + Vector3.UP * 0.03
		shadow.scale = Vector3.ONE * 0.2
		var tw := shadow.create_tween()
		tw.tween_property(shadow, "scale", Vector3.ONE, warn).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
		tw.parallel().tween_method(shadow.set_alpha, 0.1, 0.45, warn)
		tw.tween_callback(shadow.queue_free)
	if orb.shadow:
		orb.shadow.scale *= radius / meteor_radius
	orb.landed.connect(func(_p: Vector3) -> void: _impact(center, radius, power, tier))
	orb.launch(from, center)
	_play_whoosh(center, warn)

## Tiếng vút của thiên thạch: đoạn to nhất của file (~1,6 s) rơi đúng lúc chạm đất.
## Phát tại điểm rơi (không bám quả) để tiếng không bị cắt khi quả biến mất lúc chạm.
const WHOOSH_PEAK := 1.6

func _play_whoosh(center: Vector3, warn: float) -> void:
	var p := AudioManager.play_at(&"queen_meteor_whoosh", center + Vector3.UP * 2.0)
	if p:
		var offset := maxf(0.0, WHOOSH_PEAK - warn)
		if offset > 0.0:
			p.seek(offset)

func _impact(center: Vector3, radius: float, power: float, tier: int) -> void:
	if not _ok():
		return
	var hit_sfx := AudioManager.play_at(&"queen_meteor_hit", center)
	if hit_sfx and tier >= 3:
		hit_sfx.volume_db += 4.0          # Thiên thạch hoàng gia: to và trầm hơn
		hit_sfx.pitch_scale *= 0.85
	if tier < 3:
		_blast(center, radius, power, data.get_knockback(_level), [], &"orange")
		_ground_fx(&"fx_crater", center, radius * 0.6, 1.6, 0.6)
		QueenFx.once(world(), &"fx_droplet_splat_honey", center, 2.0)
		QueenFx.debris(world(), center, &"dirt", 5, 4.0)
		# Rơi gần người chơi (< 5 m): rung mạnh hơn + hitstop 25 ms.
		var near := _flat(_target_pos() - center).length() < 5.0
		_shake(6.0 if near else 3.6)
		ScreenFX.kick(Vector2(randf_range(-0.5, 0.5), 1.0), 4.0 if near else 1.5)
		if near:
			ScreenFX.hitstop(0.025)
		return
	# Hoàng gia: hitstop 0,16 s, rung cực đại, chớp trắng rồi cam.
	ScreenFX.hitstop(0.16)
	_shake(16.0)
	ScreenFX.kick(Vector2.DOWN, 14.0)
	ScreenFX.flash(0.35, 0.3)
	get_tree().create_timer(0.09, true, false, true).timeout.connect(func() -> void: ScreenFX.flash(0.22, 0.3, Color(1.0, 0.55, 0.16)))
	_vfx_once(&"burst", center + Vector3.UP * 1.2, burst_frames, 1.5)
	_shock(center, royal_radius * 1.3, &"orange")
	_shock(center, royal_radius * 0.7, &"white")
	_star(center + Vector3.UP, 2.0)
	_ground_fx(&"fx_crater", center, royal_radius * 0.6, 3.2, 1.0)
	QueenFx.debris(world(), center, &"honey", 14, 9.0)
	QueenFx.debris(world(), center, &"dirt", 10, 7.0)
	for i in 12:
		var a := randf() * TAU
		var fp := center + Vector3(cos(a), 0, sin(a)) * royal_radius * randf_range(0.3, 1.2)
		var life := randf_range(1.6, 2.6)
		QueenFx.stand(world(), &"fx_ground_fire", fp, life, 1.5)
		QueenFx.burst(world(), &"p_ember", fp + Vector3.UP * 0.4, 4, 1.5, 0.8, 2.0, 1.5,
			Color.WHITE, 30.0, Vector3.UP, false, 1.0, life)
	_mushroom_smoke(center)
	_honey_rain(center)
	_spawn_honey_pool(center)
	for i in shard_count:
		var a := TAU * i / shard_count + randf_range(-0.25, 0.25)
		var p := center + Vector3(cos(a), 0.0, sin(a)) * randf_range(shard_dist_min, shard_dist_max)
		_drop(p, shard_radius, shard_warn, power * shard_power_ratio, 1)

## Cột khói nấm sau Thiên thạch chúa: 26 khói nâu bốc 50–150 px/s (2–6 m/s), nở dần, sống 1,5–2,6 s,
## kèm quầng cam bốc theo 1,4 s.
func _mushroom_smoke(center: Vector3) -> void:
	var smoke := QueenFx.burst(world(), &"p_smoke_puff", center + Vector3.UP * 0.4, 26, 6.0, 2.6, 0.0, 3.0,
		Color(0.31, 0.25, 0.16, 0.8), 18.0, Vector3.UP, true, 3.0)
	if smoke:
		smoke.initial_velocity_min = 2.0
		smoke.lifetime_randomness = 0.42
		smoke.damping_min = 0.6
		smoke.damping_max = 1.2
		smoke.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
		smoke.emission_sphere_radius = royal_radius * 0.35
	var glow := QueenFx.glow(world(), &"p_glow_soft", center + Vector3.UP * 0.8, 1.4, 4.0, Color(1.0, 0.55, 0.15, 0.6))
	if glow:
		glow.create_tween().tween_property(glow, "position:y", glow.position.y + 4.0, 1.4) \
			.set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)

## Mưa 22 giọt mật rơi lại trong 2 s quanh hố, mỗi giọt chạm đất toé fx_droplet_splat_honey.
func _honey_rain(center: Vector3) -> void:
	for i in 22:
		var a := randf() * TAU
		var p := center + Vector3(cos(a), 0, sin(a)) * randf_range(1.0, royal_radius * 1.6)
		var d := randf_range(0.1, 1.6)
		get_tree().create_timer(d, false).timeout.connect(func() -> void:
			if is_inside_tree():
				QueenFx.burst(world(), &"p_droplet_honey", p + Vector3.UP * 4.0, 1, 0.1, 0.45, -20.0, 1.6,
					Color.WHITE, 0.0, Vector3.DOWN)
				get_tree().create_timer(0.42, false).timeout.connect(func() -> void:
					if is_inside_tree():
						QueenFx.once(world(), &"fx_droplet_splat_honey", p, 2.0)))

func _on_screen(p: Vector3) -> bool:
	var cam := get_viewport().get_camera_3d()
	if cam == null or cam.is_position_behind(p):
		return false
	return get_viewport().get_visible_rect().has_point(cam.unproject_position(p))

func _spawn_honey_pool(pos: Vector3) -> void:
	var radius := data.get_area_size(_level).x
	spawn_entity(puddle_scene, pos, _level, Vector3.FORWARD, func(e: SkillEntity) -> void:
		e.set(&"puddle_duration", puddle_duration - 1.0)
		e.set(&"loop_sound", &"")
		e.set(&"end_fade", 1.0)
		if puddle_status:
			e.set(&"poison_status", puddle_status)
		QueenFx.use_pool_sprite(e, &"fx_honey_puddle", radius)
		# Frame 0–3 loang trong 0,18 s (anim start 4 frame).
		e.set(&"start_speed_scale", (4.0 / 0.18) / QueenFx.FRAMES.get_animation_speed(&"fx_honey_puddle_start")))
