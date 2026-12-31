class_name ToxicGasCloud
extends Node3D

## Vùng khí độc do phản ứng Khí độc (ToxicGasReactionData) tạo ra.
## Mỗi config.tick_interval giây: cộng config.stacks_per_tick tầng Độc cho mọi mục tiêu trong config.radius.
## Hết config.lifetime: ngừng nhả khói, chờ khói tan rồi tự xoá.

var config: ToxicGasReactionData
var source: Node
## Lớp va chạm của HurtArea3D cần nhắm (cùng phe với mục tiêu đã kích phản ứng).
var mask := 0

var _time := 0.0
var _tick_left := 0.0
var _particles: CPUParticles3D
var _zone: AnimatedSprite3D
## Số vùng khí đang hoạt động: vùng cuối cùng tan thì mới tắt tiếng.
static var _alive := 0
var _sound_released := false
var _full := true
var _ended := false

func _ready() -> void:
	if config == null:
		queue_free()
		return
	CutsceneDirector.join_world_hold(self)    # cutscene giữ thế giới thì khí cũng dừng
	_full = ReactionFx.take_full_slot()
	_particles = make_particles(config)
	if not _full:
		_particles.amount = maxi(config.puff_amount / 2, 1)
	add_child(_particles)
	_particles.emitting = true
	_alive += 1
	_setup_after_placed.call_deferred()      # người tạo đặt vị trí sau add_child
	_apply_tick()                             # tick đầu ngay lúc nổ

func _physics_process(delta: float) -> void:
	if _ended:
		return
	_time += delta
	if _time >= config.lifetime:
		_end()
		return
	_tick_left -= delta
	if _tick_left <= 0.0:
		_apply_tick()

func _apply_tick() -> void:
	_tick_left += config.tick_interval
	if config.poison_status == null or not is_inside_tree():
		return
	var finder := AreaBlast.new()                # chỉ mượn find_targets
	finder.source = source if is_instance_valid(source) else null
	finder.radius = config.radius
	finder.mask = mask
	var seen := {}                               # 1 quái có thể có nhiều HurtArea (điểm yếu)
	for hurt in finder.find_targets(self, global_position):
		if seen.has(hurt.owner) or hurt.status == null:
			continue
		seen[hurt.owner] = true
		if hurt.status.resists(config.poison_status.id):
			continue
		hurt.status.apply(config.poison_status, finder.source, config.stacks_per_tick)

func _exit_tree() -> void:
	_release_sound()

## Vùng khí nằm trên đất + tiếng.
func _setup_after_placed() -> void:
	if not is_inside_tree():
		return
	AudioManager.play_at(config.sound, global_position)
	if _full:
		# Chớp cam (lửa bén) rồi ngả xanh (độc bốc hơi).
		var green := Color(0.51, 0.94, 0.35)
		ReactionFx.glow(self, global_position + Vector3.UP * 0.8, 2.25, Color(ReactionFx.FIRE_GLOW, 0.85),
			[[Color(green, 0.65), 0.09], [Color(green, 0.0), 0.26]])
	if _full and config.ember_texture:
		Vfx.burst(get_parent(), config.ember_texture, global_position + Vector3.UP * 0.8, 8, 2.5, 0.8, 0.25, ReactionFx.EMBER_GRAVITY)
	if config.zone_frames == null:
		return
	_zone = Vfx.make_sprite(config.zone_frames, &"start", 0.03125, Vector2.ZERO, false)
	_zone.axis = Vector3.AXIS_Y
	_zone.alpha_cut = SpriteBase3D.ALPHA_CUT_DISABLED
	_zone.render_priority = -1
	add_child(_zone)
	_zone.global_position = Ground.snap(self, global_position) + Vector3.UP * 0.02
	# Ảnh vẽ sẵn phối cảnh elip 2:1, nằm phẳng thì kéo chiều sâu gấp đôi để thành vòng tròn đúng bán kính.
	_zone.scale = Vector3(1.0, 1.0, 2.0) * config.radius / 3.0
	_zone.animation_finished.connect(_zone.play.bind(&"loop"))
	_zone.play(&"start")

func _release_sound() -> void:
	if _sound_released or config == null:
		return
	_sound_released = true
	_alive -= 1
	if _alive <= 0:
		AudioManager.stop_sound(config.sound, 0.5)

func _end() -> void:
	_ended = true
	_release_sound()
	if _zone:
		_zone.create_tween().tween_property(_zone, ^"modulate:a", 0.0, 0.4)
	if _particles:
		_particles.emitting = false
		get_tree().create_timer(_particles.lifetime + 0.1, false).timeout.connect(queue_free)
	else:
		queue_free()

## static để ShaderPrewarm tạo được mẫu mà không cần vùng khí thật.
static func make_particles(config: ToxicGasReactionData) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	var mesh := QuadMesh.new()
	mesh.size = Vector2(config.puff_size, config.puff_size)
	var mat := MaterialBank.shared([&"toxic_puff", config], func() -> StandardMaterial3D:
		var m := StandardMaterial3D.new()
		m.albedo_texture = _puff_texture(config)
		m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		m.vertex_color_use_as_albedo = true
		m.particles_anim_h_frames = config.puff_frames
		m.particles_anim_v_frames = 1
		m.particles_anim_loop = false
		m.no_depth_test = false
		return m)
	mesh.material = mat
	p.mesh = mesh
	p.amount = config.puff_amount
	p.lifetime = 0.9
	p.explosiveness = 0.15
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(config.radius * 0.75, 0.25, config.radius * 0.75)
	p.position = Vector3.UP * 0.4
	p.direction = Vector3.UP
	p.spread = 60.0
	p.initial_velocity_min = 0.2
	p.initial_velocity_max = 0.7
	p.gravity = Vector3(0, 0.4, 0)
	p.anim_speed_min = 1.0
	p.anim_speed_max = 1.0
	var ramp := Gradient.new()
	var c := config.color
	ramp.offsets = PackedFloat32Array([0.0, 0.25, 1.0])
	ramp.colors = PackedColorArray([Color(c, 0.0), c, Color(c, 0.0)])
	p.color_ramp = ramp
	return p

static func _puff_texture(config: ToxicGasReactionData) -> Texture2D:
	if config.puff_texture == null or config.puff_region.size == Vector2.ZERO:
		return config.puff_texture
	var t := AtlasTexture.new()
	t.atlas = config.puff_texture
	t.region = config.puff_region
	return t
