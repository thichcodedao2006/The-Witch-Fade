class_name FlameTrail
extends SkillEntity

## Vệt lửa HOA-02. FlameChargeSkill sinh ngay lúc bắt đầu lướt (spawn_position = điểm xuất phát,
## aim_dir = hướng lướt) rồi gọi extend_to() mỗi bước: người chơi đi tới đâu, đám lửa đất mọc tới đó.
## Mỗi đám là một sprite billboard độc lập: flame_start → flame_loop (khung ngẫu nhiên) → flame_end.
## Gây đòn mỗi trail_tick giây lên quái trong hộp phủ quãng đã lướt, trong trail_duration giây.

## HOA-02_frames.tres
@export var frames: SpriteFrames
@export var pixel_size := 0.03125
## Khung 32×36, chân lửa (16, 33) → dịch hình lên 15 px.
@export var flame_offset := Vector2(0, 15)
## Khoảng cách giữa hai đám lửa dọc đường (m).
@export var flame_spacing := 0.45
## Lệch ngẫu nhiên sang hai bên đường (m, mỗi bên).
@export var side_jitter := 0.3
@export var flame_scale := Vector2(0.85, 1.15)
## Đám lửa tắt lệch nhau ngẫu nhiên trong khoảng này (giây).
@export var end_spread := 0.3
@export var probe_height := 0.5
@export var start_anim: StringName = &"flame_start"
@export var loop_anim: StringName = &"flame_loop"
@export var end_anim: StringName = &"flame_end"

var _d: FlameChargeSkillData
var _mask := 0
var _width := 1.2
var _length := 0.0          # quãng đã lướt tính từ spawn_position (m)
var _laid := 0.0            # vị trí đám lửa gần nhất đã đặt (m)
var _time_left := 3.0
var _tick_left := 0.5
var _active := false

func _ready() -> void:
	_d = data as FlameChargeSkillData
	if _d == null:
		push_warning("FlameTrail: cần FlameChargeSkillData")
		queue_free()
		return
	_mask = caster.target_hurt_mask
	_width = _d.get_width(level)
	_time_left = _d.get_trail_duration(level)
	_tick_left = _d.trail_tick                  # nhịp đầu sau trail_tick: không cộng dồn với đòn xuyên
	_laid = -flame_spacing * 0.6                # đám đầu tiên ngay sát điểm xuất phát
	_active = true

## Kéo vệt lửa tới điểm này (người lướt vừa đi tới). Đặt thêm đám lửa cho quãng mới.
func extend_to(point: Vector3) -> void:
	if not _active:
		return
	var along := (point - global_position).dot(aim_dir)
	if along <= _length:
		return
	_length = along
	while _laid + flame_spacing <= _length:
		_laid += flame_spacing
		_spawn_flame(_laid)

func _physics_process(delta: float) -> void:
	if not _active:
		return
	_time_left -= delta
	_tick_left -= delta
	if _tick_left <= 0.0:
		_tick_left += _d.trail_tick
		_burn()
	if _time_left <= 0.0:
		_active = false                          # các đám lửa tự tắt theo hẹn riêng
		await wait(end_spread + Vfx.anim_length(frames, end_anim) + 0.1 if frames else 0.1)
		if is_inside_tree():
			queue_free()

func _burn() -> void:
	var power := _d.get_trail_dps(level) * _d.trail_tick
	var src: Node = caster if is_instance_valid(caster) else null
	var seen := {}
	for hurt in _find_targets():
		if seen.has(hurt.owner):
			continue
		seen[hurt.owner] = true
		var p := DamagePacket.new()
		p.source = src
		p.skill_id = data.id
		p.element = data.element
		p.power = power
		p.can_trigger_reaction = false
		p.hit_position = hurt.global_position
		hurt.receive_hit(p)

## Mọi HurtArea3D trong hộp phủ quãng đã lướt.
func _find_targets() -> Array[HurtArea3D]:
	var out: Array[HurtArea3D] = []
	if _length < 0.1:
		return out
	var shape := BoxShape3D.new()
	shape.size = Vector3(_width, 2.0, _length)
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = shape
	q.transform = Transform3D(Basis.looking_at(aim_dir, Vector3.UP),
		global_position + aim_dir * _length * 0.5 + Vector3.UP * probe_height)
	q.collision_mask = _mask
	q.collide_with_areas = true
	q.collide_with_bodies = false
	for r in get_world_3d().direct_space_state.intersect_shape(q, 32):
		var hurt := r.collider as HurtArea3D
		if hurt and hurt.owner != caster and hurt.health and not hurt.health.is_dead \
			and not hurt.is_flying():        # vệt lửa trên đất: quái bay không dính
			out.append(hurt)
	return out

# ---------- Đám lửa ----------

func _spawn_flame(at: float) -> void:
	if frames == null or not frames.has_animation(start_anim):
		return
	var side := Vector3(-aim_dir.z, 0.0, aim_dir.x) * randf_range(-side_jitter, side_jitter)
	var s := Vfx.make_sprite(frames, start_anim, pixel_size, flame_offset, true)
	s.alpha_cut = SpriteBase3D.ALPHA_CUT_DISABLED     # giữ khói mờ ở flame_end
	s.flip_h = randf() < 0.5
	add_child(s)
	s.position = aim_dir * maxf(at, 0.0) + side
	s.scale = Vector3.ONE * randf_range(flame_scale.x, flame_scale.y)
	_run_flame(s)

func _run_flame(s: AnimatedSprite3D) -> void:
	s.play(start_anim)
	await s.animation_finished
	if not is_instance_valid(s):
		return
	s.play(loop_anim)
	s.frame = randi() % maxi(frames.get_frame_count(loop_anim), 1)
	await wait(_time_left + randf() * end_spread)
	if not is_instance_valid(s):
		return
	if frames.has_animation(end_anim):
		s.play(end_anim)
		await s.animation_finished
	if is_instance_valid(s):
		s.queue_free()
