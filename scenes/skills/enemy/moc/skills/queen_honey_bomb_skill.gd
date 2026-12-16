class_name QueenHoneyBombSkill
extends QueenSkillBase

## Chiêu 4 GĐ1 · Mật độc lan tràn:
## tụ độc ở miệng 0,6 s → phun 3 bom mật (ThrowArc) cách nhau 0,12 s, rơi theo HƯỚNG CHẠY của người chơi:
## tâm vùng k = người chơi + hướng chạy × spacing × (k + 0,5). Vòng báo tím r 3 m trong lúc bom bay
## (0,7 + 0,12k s) → chạm đất: nổ toé tầng Vừa r 1,5 m → vũng độc (puddle_scene) tồn tại pool_duration giây.
## Bom và tụ độc phát từ MOUTH. Bán kính vũng lấy từ SkillData.area_size.

const QBEE02: SpriteFrames = preload("res://assets/monsters/moc/queen_bee/vfx/QBEE-02/QBEE-02_frames.tres")

@export var orb_scene: PackedScene
@export var puddle_scene: PackedScene
@export var bomb_count := 3
@export var spacing := 4.5
@export var charge_dur := 0.6
@export var bomb_gap := 0.12
@export var flight_time := 0.7
@export var flight_step := 0.12
@export var pool_duration := 6.0
@export var splash_radius := 1.5
@export var after_wait := 1.0

func _run(_dir: Vector3, _target: Vector3) -> void:
	_face(_target_pos())
	_anim("spit")
	var glow := _charge(_mouth_pos().y - q.global_position.y, &"poison", charge_dur, 1.2)
	if not await _wait(charge_dur):
		return
	if glow:
		glow.queue_free()

	var run_dir := _flat(_target_vel())
	if run_dir == Vector3.ZERO:
		run_dir = _dir_to(_target_pos())
	var radius := data.get_area_size(_level).x
	var origin_y := _target_pos()
	for k in bomb_count:
		var center := _on_ground(origin_y + run_dir * spacing * (k + 0.5))
		var t := flight_time + flight_step * k
		_circle(center, radius, COL_POISON, t)
		_throw(center, t)
		_shake(1.6)
		if not await _wait(bomb_gap):
			return
	await _wait(after_wait)
	_anim(q.anim_idle)

func _throw(center: Vector3, t: float) -> void:
	var orb := orb_scene.instantiate() as ThrowArc
	if orb == null:
		return
	orb.min_flight_time = t
	orb.max_flight_time = t
	var from := _mouth_pos()
	add_to_world(orb, from)
	AudioManager.play_at(&"queen_energy_bullet", from)
	QueenFx.muzzle(world(), from, _flat(center - from), &"poison")
	var body := orb.body as AnimatedSprite3D
	if body:
		body.sprite_frames = QueenFx.FRAMES
		body.pixel_size = QueenFx.PX
		body.offset = Vector2.ZERO
		body.play(&"spr_honey_bomb")
		# Vệt giọt độc rơi theo đường bay.
		var drip := QueenFx.burst(body, &"p_droplet_poison", from, 10, 0.5, 0.6, -12.0, 1.5,
			Color.WHITE, 30.0, Vector3.DOWN, false, 1.0, t)
		if drip:
			drip.position = Vector3.ZERO
	orb.landed.connect(_on_landed)
	orb.launch(from, center)

func _on_landed(pos: Vector3) -> void:
	if not is_instance_valid(caster) or (caster.health and caster.health.is_dead):
		return
	# Nổ toé tầng Vừa: vòng tím r × 1,2 + sao chớp ×0,7, 12 mảnh độc, 18 giọt tím, QBEE-02 splash ×2,4 nhuộm tím.
	QueenFx.shockwave(world(), pos, splash_radius * 1.2, &"poison")
	QueenFx.once(world(), &"fx_impact_star", pos + Vector3.UP * 0.5, 0.7 * 1.5, Color(0.85, 0.6, 1.0))
	QueenFx.glow(world(), &"p_glow_ground", pos, 0.4, splash_radius * 2.0, Color(0.7, 0.35, 1.0, 0.8))
	QueenFx.burst(world(), &"p_shard_poison", pos + Vector3.UP * 0.3, 12, 6.0, 0.9, -18.0, 1.2,
		Color.WHITE, 75.0)
	QueenFx.burst(world(), &"p_droplet_poison", pos + Vector3.UP * 0.3, 18, 6.0, 0.6, -16.0, 1.6)
	var sp := Vfx.spawn_once(world(), QBEE02, &"splash", pos, 0.03125 * 2.4, Vector2(0, 10), true)
	if sp:
		sp.alpha_cut = SpriteBase3D.ALPHA_CUT_DISABLED
		sp.sorting_offset = 1.0
		sp.modulate = Color(0.8, 0.55, 1.0)
	_juice(2)
	var radius := data.get_area_size(_level).x
	spawn_entity(puddle_scene, pos, _level, Vector3.FORWARD, func(e: SkillEntity) -> void:
		e.set(&"puddle_duration", pool_duration)
		e.set(&"blink_last", 1.0)
		QueenFx.use_pool_sprite(e, &"fx_poison_pool", radius))
