class_name ReactionFx
extends RefCounted

## Hình, rung, dừng hình và tiếng của phản ứng Bùng nổ / Bùng Cháy. Chỉ là hiệu ứng, không gây sát thương.
## Khí độc có vùng riêng: xem ToxicGasCloud.

## Vị trí các ngọn lửa quanh chân mục tiêu (m).
const FLAME_SPOTS: Array[Vector3] = [
	Vector3(-0.62, 0.0, -0.19), Vector3(0.6, 0.0, -0.25), Vector3(-0.22, 0.0, 0.12), Vector3(0.28, 0.0, 0.12)]
## Lửa bén chậm hơn lúc dây siết chừng này giây.
const IGNITE_DELAY := 0.16
const FIRE_GLOW := Color(1.0, 0.57, 0.18)
const EMBER_GRAVITY := -4.4

## Tối đa bấy nhiêu phản ứng có hiệu ứng đầy đủ trong mỗi FULL_WINDOW_MS mili giây.
const FULL_LIMIT := 4
const FULL_WINDOW_MS := 250
const HITSTOP_GAP_MS := 400

static var _glow_material: StandardMaterial3D
static var _slot_start := -1000
static var _slot_count := 0
static var _next_hitstop := 0

# ---------- Bùng nổ ----------

## Lửa trên mục tiêu co lại cfg.windup giây rồi nổ theo cỡ ứng với số stack.
static func burst(target: Node3D, stacks: int, cfg: BurstData) -> void:
	var tier := cfg.get_tier(stacks)
	if tier == null or target == null or target.get_parent() == null:
		return
	var world := target.get_parent()
	var pos := target.global_position            # chốt vị trí: mục tiêu có thể chết / di chuyển trước khi nổ
	var floor_pos := Ground.snap(target, pos)
	var full := take_full_slot()
	if full and cfg.windup_frames and cfg.windup > 0.0:
		var s := Vfx.spawn(world, cfg.windup_frames, cfg.windup_anim, pos + Vector3.UP * 0.9, 0.06)
		Vfx.draw_on_top(s)
		var shrink := s.create_tween()
		shrink.tween_property(s, ^"scale", Vector3.ONE * 0.25, cfg.windup)
		shrink.tween_callback(s.queue_free)
		if cfg.ember_texture:
			_suck_in(world, cfg.ember_texture, pos + Vector3.UP * 1.25, cfg.windup)
	_squash(target, cfg.windup)
	var tw := world.create_tween()               # gắn với world: đổi map thì tự hủy
	tw.tween_interval(maxf(cfg.windup, 0.001))
	tw.tween_callback(_burst_hit.bind(world, pos, floor_pos, tier, cfg, full))

static func _burst_hit(world: Node, pos: Vector3, floor_pos: Vector3, tier: BurstTier, cfg: BurstData,
		full: bool) -> void:
	if full:
		glow(world, pos + Vector3.UP * 0.9, tier.glow_radius, Color(FIRE_GLOW, 0.8), [[Color(FIRE_GLOW, 0.0), 0.35]])
	if tier.frames and tier.frames.has_animation(tier.anim):
		var s := Vfx.spawn_once(world, tier.frames, tier.anim, pos, tier.pixel_size, tier.offset)
		s.alpha_cut = SpriteBase3D.ALPHA_CUT_DISABLED
		Vfx.draw_on_top(s)
	if cfg.ground_frames and cfg.ground_frames.has_animation(cfg.ground_anim):
		var ring := Vfx.make_sprite(cfg.ground_frames, cfg.ground_anim, tier.pixel_size, Vector2.ZERO, false)
		_lay_flat(world, ring, floor_pos, Vector3.ONE * tier.ground_scale)
		ring.play(cfg.ground_anim)
		ring.animation_finished.connect(ring.queue_free)
	if full and cfg.scorch_texture:
		var scorch := Sprite3D.new()
		scorch.texture = cfg.scorch_texture
		scorch.pixel_size = tier.pixel_size
		scorch.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		# Ảnh vẽ sẵn phối cảnh elip 2:1, nằm phẳng thì kéo chiều sâu gấp đôi để nhìn đúng như ảnh.
		_lay_flat(world, scorch, floor_pos, Vector3(1.5, 1.0, 3.0) * tier.ground_scale)
		var fade := scorch.create_tween()
		fade.tween_interval(cfg.scorch_time)
		fade.tween_property(scorch, ^"modulate:a", 0.0, 0.6)
		fade.tween_callback(scorch.queue_free)
	if full and cfg.ember_texture and tier.ember_amount > 0:
		Vfx.burst(world, cfg.ember_texture, pos + Vector3.UP * 0.8, tier.ember_amount, tier.ember_speed,
			0.9, 0.25, EMBER_GRAVITY)
	_shake(world, tier.shake_strength, tier.shake_duration)
	_hitstop(tier.hitstop)
	if tier.sound != &"":
		AudioManager.play_at(tier.sound, pos)

# ---------- Bùng Cháy ----------

## Dây leo siết rồi cháy từ chân lên, lửa dưới chân cháy tiếp cfg.flame_time giây. Hình bám theo mục tiêu.
static func plant_burn(target: Node3D, cfg: PlantBurnReactionData) -> void:
	if target == null or target.get_parent() == null:
		return
	var pos := target.global_position
	if cfg.vine_frames and cfg.vine_frames.has_animation(cfg.vine_anim):
		var vine := Vfx.spawn_once(target, cfg.vine_frames, cfg.vine_anim, pos, cfg.vine_pixel_size, cfg.vine_offset)
		Vfx.draw_on_top(vine)
	if cfg.flame_frames:
		for i in FLAME_SPOTS.size():
			_flame(target, pos + FLAME_SPOTS[i], IGNITE_DELAY + i * 0.04, cfg)
	if take_full_slot():
		var tw := target.create_tween()          # tàn lửa và lá cháy bay lên làm hai đợt khi lửa đã bén
		tw.tween_interval(IGNITE_DELAY)
		tw.tween_callback(_plant_lit.bind(target, cfg))
		tw.tween_interval(0.35)
		tw.tween_callback(_plant_embers.bind(target, cfg, 7, 3, 1.4))
	_shake(target, cfg.shake_strength, 0.2)
	AudioManager.play_at(cfg.sound, pos)

static func _plant_lit(target: Node3D, cfg: PlantBurnReactionData) -> void:
	_plant_embers(target, cfg, 14, 7, 0.9)
	glow(target, target.global_position + Vector3.UP * 0.7, 1.8, Color(FIRE_GLOW, 0.65),
		[[Color(FIRE_GLOW, 0.65), 0.6], [Color(FIRE_GLOW, 0.25), 0.2],
		[Color(FIRE_GLOW, 0.25), maxf(cfg.flame_time - 0.8, 0.0)], [Color(FIRE_GLOW, 0.0), 0.5]])

static func _plant_embers(target: Node3D, cfg: PlantBurnReactionData, embers: int, leaves: int, height: float) -> void:
	var at := target.global_position + Vector3.UP * height
	if cfg.ember_texture:
		Vfx.burst(target.get_parent(), cfg.ember_texture, at, embers, 2.7, 0.9, 0.25, EMBER_GRAVITY)
	if cfg.leaf_texture:
		Vfx.burst(target.get_parent(), cfg.leaf_texture, at, leaves, 2.4, 0.9, 0.25, EMBER_GRAVITY)

static func _flame(target: Node3D, pos: Vector3, delay: float, cfg: PlantBurnReactionData) -> void:
	var s := Vfx.make_sprite(cfg.flame_frames, &"flame_start", 0.03125, Vector2(0, 15))
	s.visible = false
	Vfx.draw_on_top(s)
	target.add_child(s)
	s.global_position = pos
	s.animation_finished.connect(func() -> void:
		if s.animation == &"flame_start":
			s.play(&"flame_loop")
		else:
			s.queue_free())
	var tw := s.create_tween()
	tw.tween_interval(delay)
	tw.tween_callback(func() -> void:
		s.visible = true
		s.play(&"flame_start"))
	tw.tween_interval(cfg.flame_time)
	tw.tween_callback(s.play.bind(&"flame_end"))

# ---------- Dùng chung ----------

## Quầng sáng tròn cộng màu, luôn quay về camera. steps: [[màu đích, giây], …] chạy lần lượt rồi tự xóa.
static func glow(parent: Node, pos: Vector3, radius: float, color: Color, steps: Array) -> void:
	if radius <= 0.0:
		return
	var s := _make_glow(radius, color)
	parent.add_child(s)
	s.global_position = pos
	var tw := s.create_tween()
	for step: Array in steps:
		tw.tween_property(s, ^"modulate", step[0], step[1])
	tw.tween_callback(s.queue_free)

## Mọi quầng sáng dùng chung một vật liệu; màu riêng nằm ở modulate.
static func _make_glow(radius: float, color: Color) -> Sprite3D:
	if _glow_material == null:
		var ramp := Gradient.new()
		ramp.colors = PackedColorArray([Color.WHITE, Color(1, 1, 1, 0)])
		var tex := GradientTexture2D.new()
		tex.gradient = ramp
		tex.fill = GradientTexture2D.FILL_RADIAL
		tex.fill_from = Vector2(0.5, 0.5)
		tex.fill_to = Vector2(1.0, 0.5)
		_glow_material = StandardMaterial3D.new()
		_glow_material.albedo_texture = tex
		_glow_material.vertex_color_use_as_albedo = true
		_glow_material.vertex_color_is_srgb = true
		_glow_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_glow_material.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		_glow_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_glow_material.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		_glow_material.no_depth_test = true
	var s := Sprite3D.new()
	s.texture = _glow_material.albedo_texture
	s.material_override = _glow_material
	s.pixel_size = radius * 2.0 / s.texture.get_width()
	s.modulate = color
	s.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return s

## Còn suất hiệu ứng đầy đủ không. Nổ đồng loạt nhiều quái: chỉ vài con đầu có quầng sáng, hạt, vết cháy;
## các con sau chỉ còn hình nổ và vòng đất, nhìn vẫn đủ mà không dồn tải vào một khung hình.
static func take_full_slot() -> bool:
	var now := Time.get_ticks_msec()
	if now - _slot_start > FULL_WINDOW_MS:
		_slot_start = now
		_slot_count = 0
	_slot_count += 1
	return _slot_count <= FULL_LIMIT

## Dừng hình, nhưng không lặp lại liên tục khi nổ dây chuyền (nhiều lần dừng sát nhau trông như giật).
static func _hitstop(seconds: float) -> void:
	var now := Time.get_ticks_msec()
	if seconds <= 0.0 or now < _next_hitstop:
		return
	_next_hitstop = now + HITSTOP_GAP_MS
	ScreenFX.hitstop(seconds)

## Mẫu cho ShaderPrewarm: mỗi kiểu vật liệu của phản ứng một node, để shader biên dịch xong lúc đang tải.
static func add_prewarm_samples(parent: Node) -> void:
	var cfg := BurnBurst.DEFAULT
	# load chứ không preload: script của .tres này gọi ngược lại ReactionFx, preload sẽ thành vòng.
	var gas := load("res://resources/combat/reaction/toxic_gas.tres") as ToxicGasReactionData
	var blast := Vfx.make_sprite(cfg.ground_frames, cfg.ground_anim, 0.01)
	blast.alpha_cut = SpriteBase3D.ALPHA_CUT_DISABLED
	Vfx.draw_on_top(blast)
	parent.add_child(blast)
	var flame := Vfx.make_sprite(cfg.windup_frames, cfg.windup_anim, 0.01)
	Vfx.draw_on_top(flame)
	parent.add_child(flame)
	var flat := Vfx.make_sprite(cfg.ground_frames, cfg.ground_anim, 0.01, Vector2.ZERO, false)
	flat.alpha_cut = SpriteBase3D.ALPHA_CUT_DISABLED
	flat.render_priority = -1
	parent.add_child(flat)
	parent.add_child(_make_glow(0.5, FIRE_GLOW))
	for on_top: bool in [false, true]:
		var p := CPUParticles3D.new()
		p.mesh = Vfx.particle_mesh(cfg.ember_texture, 0.22 if on_top else 0.25, on_top)
		p.amount = 4
		parent.add_child(p)
	parent.add_child(ToxicGasCloud.make_particles(gas))

## Đốm lửa bị hút vào tâm trong time giây.
static func _suck_in(world: Node, texture: Texture2D, pos: Vector3, time: float) -> void:
	const RADIUS := 1.3
	var p := CPUParticles3D.new()
	p.mesh = Vfx.particle_mesh(texture, 0.22, true)
	p.amount = 12
	p.lifetime = time
	p.one_shot = true
	p.explosiveness = 1.0
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE_SURFACE
	p.emission_sphere_radius = RADIUS
	p.gravity = Vector3.ZERO
	# Đứng yên rồi tăng tốc vào tâm: quãng đường = a·t²/2, dừng cách tâm một chút.
	p.radial_accel_min = -1.8 * RADIUS / (time * time)
	p.radial_accel_max = p.radial_accel_min
	world.add_child(p)
	p.global_position = pos
	p.emitting = true
	p.finished.connect(p.queue_free)

## Thân mục tiêu bóp lại theo nhịp hút rồi bẹt ra khi nổ, xong trở về đúng cỡ gốc.
static func _squash(target: Node3D, windup: float) -> void:
	var flash := target.get(&"hit_flash") as HitFlash
	if flash == null or flash.sprite == null:
		return
	var s := flash.sprite
	# Nhớ cỡ gốc: nổ chồng lên nhau vẫn trả về đúng cỡ, không bị méo dần.
	var base: Vector3 = s.get_meta(&"reaction_base_scale", s.scale)
	s.set_meta(&"reaction_base_scale", base)
	var tw := s.create_tween()
	tw.tween_property(s, ^"scale", base * Vector3(0.84, 1.16, 1.0), maxf(windup, 0.001))
	tw.tween_property(s, ^"scale", base, 0.14).from(base * Vector3(1.18, 0.82, 1.0))

## Đặt sprite nằm phẳng trên đất, vẽ dưới các hình khác.
static func _lay_flat(world: Node, s: SpriteBase3D, floor_pos: Vector3, scale: Vector3) -> void:
	s.axis = Vector3.AXIS_Y
	s.alpha_cut = SpriteBase3D.ALPHA_CUT_DISABLED
	s.render_priority = -1
	world.add_child(s)
	s.global_position = floor_pos + Vector3.UP * 0.02
	s.scale = scale

static func _shake(from: Node, strength: float, duration: float) -> void:
	if strength > 0.0 and from.is_inside_tree():
		from.get_tree().call_group(Constants.Groups.CAMERA_RIG, &"shake", strength, duration)
