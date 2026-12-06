class_name HellfireZone
extends SkillEntity

## Vùng lửa nằm trên đất của HOA-07: hố nứt cháy (crack_*) hoặc vũng lửa (pool_*).
## HellfireSkill gán các trường bên dưới qua before_add của spawn_entity() rồi mới thêm vào thế giới.
## launch_from khác Vector3.INF: trước tiên một cục lửa (pool_shot) bay vòng cung từ launch_from
## tới chỗ này, chạm đất mới thành vùng.
## Gây đòn mỗi tick giây lên quái trong bán kính; cứ burn_every giây thì kèm +1 Cháy.

## HOA-07_frames.tres
@export var frames: SpriteFrames
@export var pixel_size := 0.03125
## Khung ember 16×16, chân lửa y = 14 → dịch hình lên 6 px.
@export var ember_offset := Vector2(0, 6)
@export var ember_scale := 2.0
@export var probe_height := 0.5

var radius := 1.0
var duration := 5.0
var dps := 20.0
var tick := 0.5
var burn_every := 1.0
var burn_status: StatusData
## Bán kính hình vẽ (m) ở scale 1: crack = 4.5, pool = 1.16.
var art_radius := 1.0
var start_anim: StringName = &"pool_start"
var loop_anim: StringName = &"pool_loop"
var end_anim: StringName = &"pool_end"
## Số đốm lửa billboard rải trên vùng.
var flame_count := 0
var launch_from := Vector3.INF
var launch_time := 0.5
var launch_height := 2.5

var _ground: AnimatedSprite3D
var _flames: Array[AnimatedSprite3D] = []
var _tick_left := 0.0
var _burn_acc := 0.0
var _time_left := 0.0
var _active := false

func _ready() -> void:
	if frames == null:
		push_warning("HellfireZone: chưa gán frames")
		queue_free()
		return
	if launch_from != Vector3.INF:
		await _fly_in()
		if not still_valid():
			return
	_start()

## Cục lửa bay từ launch_from tới đây theo vòng cung.
func _fly_in() -> void:
	var shot := Vfx.spawn(get_parent(), frames, &"pool_shot", launch_from, pixel_size)
	var t := 0.0
	while t < launch_time:
		await get_tree().physics_frame
		if not is_inside_tree():
			break
		t += get_physics_process_delta_time()
		var k := minf(t / launch_time, 1.0)
		shot.global_position = launch_from.lerp(global_position, k) \
			+ Vector3.UP * (4.0 * k * (1.0 - k) * launch_height)
	if is_instance_valid(shot):
		shot.queue_free()

func _start() -> void:
	_ground = Vfx.make_sprite(frames, start_anim, pixel_size, Vector2.ZERO, false)
	_ground.alpha_cut = SpriteBase3D.ALPHA_CUT_DISABLED   # giữ vùng cháy sém mờ
	_ground.render_priority = -1
	_ground.flip_h = randf() < 0.5
	add_child(_ground)
	lay_flat(_ground)
	_ground.scale = Vector3.ONE * (radius / maxf(art_radius, 0.01))
	_ground.play(start_anim)
	_ground.animation_finished.connect(_on_start_finished, CONNECT_ONE_SHOT)
	for i in flame_count:
		_spawn_flame()
	_time_left = duration
	_tick_left = tick
	_burn_acc = 0.0
	_active = true

func _on_start_finished() -> void:
	if is_instance_valid(_ground) and _active:
		_ground.play(loop_anim)

func _spawn_flame() -> void:
	var a := randf() * TAU
	var r := sqrt(randf()) * radius * 0.85
	var s := Vfx.make_sprite(frames, &"ember", pixel_size, ember_offset, true)
	s.scale = Vector3.ONE * ember_scale * randf_range(0.8, 1.2)
	add_child(s)
	s.position = Vector3(cos(a) * r, 0.0, sin(a) * r)
	s.play(&"ember")
	s.frame = randi() % maxi(frames.get_frame_count(&"ember"), 1)
	_flames.append(s)

func _physics_process(delta: float) -> void:
	if not _active:
		return
	_time_left -= delta
	_tick_left -= delta
	if _tick_left <= 0.0:
		_tick_left += tick
		_burn_acc += tick
		var add_burn := burn_every > 0.0 and _burn_acc >= burn_every - 0.001
		if add_burn:
			_burn_acc -= burn_every
		_hit(add_burn)
	if _time_left <= 0.0:
		_finish()

func _hit(add_burn: bool) -> void:
	var finder := AreaBlast.new()                # chỉ mượn find_targets
	finder.source = caster if is_instance_valid(caster) else null
	finder.radius = radius
	finder.mask = caster.target_hurt_mask if is_instance_valid(caster) else 0
	finder.ground_only = true                    # vũng / hố nứt trên đất: quái bay không dính
	var seen := {}
	for hurt in finder.find_targets(self, global_position + Vector3.UP * probe_height):
		if seen.has(hurt.owner):
			continue
		seen[hurt.owner] = true
		var p := DamagePacket.new()
		p.source = finder.source
		p.skill_id = data.id
		p.element = data.element
		p.power = dps * tick
		p.can_trigger_reaction = false
		if add_burn and burn_status:
			var st: Array[StatusData] = [burn_status]
			p.apply_statuses = st
		p.hit_position = hurt.global_position
		hurt.receive_hit(p)

func _finish() -> void:
	_active = false
	for f in _flames:
		if is_instance_valid(f):
			f.queue_free()
	_flames.clear()
	if is_instance_valid(_ground) and frames.has_animation(end_anim):
		_ground.play(end_anim)
		await _ground.animation_finished
	if is_inside_tree():
		queue_free()
