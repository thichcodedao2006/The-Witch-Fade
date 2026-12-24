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
var _ended := false

func _ready() -> void:
	if config == null:
		queue_free()
		return
	CutsceneDirector.join_world_hold(self)    # cutscene giữ thế giới thì khí cũng dừng
	_particles = _make_particles()
	add_child(_particles)
	_particles.emitting = true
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

func _end() -> void:
	_ended = true
	if _particles:
		_particles.emitting = false
		get_tree().create_timer(_particles.lifetime + 0.1, false).timeout.connect(queue_free)
	else:
		queue_free()

func _make_particles() -> CPUParticles3D:
	var p := CPUParticles3D.new()
	var mesh := QuadMesh.new()
	mesh.size = Vector2(config.puff_size, config.puff_size)
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = _puff_texture()
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mat.vertex_color_use_as_albedo = true
	mat.no_depth_test = false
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
	p.scale_amount_min = 0.8
	p.scale_amount_max = 1.6
	var ramp := Gradient.new()
	var c := config.color
	ramp.offsets = PackedFloat32Array([0.0, 0.25, 1.0])
	ramp.colors = PackedColorArray([Color(c, 0.0), c, Color(c, 0.0)])
	p.color_ramp = ramp
	return p

func _puff_texture() -> Texture2D:
	if config.puff_texture == null or config.puff_region.size == Vector2.ZERO:
		return config.puff_texture
	var t := AtlasTexture.new()
	t.atlas = config.puff_texture
	t.region = config.puff_region
	return t
