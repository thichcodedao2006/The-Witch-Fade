class_name QueenSummonSkill
extends SkillInstance

## QBEE-03 Triệu hồi ong rừng:
## 1. Chạy anim summon + vòng call bám chân Ong chúa trên đất.
## 2. Tại 0.4 s: hiện VFX spawn tại 2 điểm (Phase 1) hoặc 3 điểm (Phase 2) quanh Ong chúa
##    (tự tránh vách tường, tôn trọng giới hạn summon_max_alive của QueenBee).
## 3. Sau 0.45 s: sinh ong rừng (bee.tscn, xp = 0 để tránh farm vô hạn) và đăng ký với QueenBee.

signal skill_finished

@export var bee_scene: PackedScene
@export var vfx_frames: SpriteFrames
@export_flags_3d_physics var world_mask := 1

@export_group("Số lượng & Vị trí")
@export var phase1_count := 2
@export var phase2_count := 3
@export var spawn_radius := 2.8

@export_group("Nhịp thi triển")
@export var spawn_vfx_delay := 0.4
@export var bee_appear_delay := 0.45
@export var call_duration := 1.4
@export var vfx_pixel_size := 0.03125

var _running := false
var _cancelled := false
var _call_vfx: AnimatedSprite3D = null

func is_running() -> bool:
	return _running

func cancel() -> void:
	_cancelled = true
	_clear_call_vfx()
	var q := caster as QueenBee
	if q and is_instance_valid(q) and q.active_boss_skill == self:
		q.active_boss_skill = null
	_running = false

func _execute(_level: int, _dir: Vector3, _target: Vector3) -> void:
	var q := caster as QueenBee
	if q == null or (q.health and q.health.is_dead):
		return
	_run(q)

func _run(q: QueenBee) -> void:
	_running = true
	_cancelled = false
	q.active_boss_skill = self

	q.play_anim("summon")
	q.replay_animation()
	_spawn_call_vfx(q)

	if not await _wait_seconds(q, spawn_vfx_delay):
		return

	var wanted := phase2_count if q.phase >= 1 else phase1_count
	var count := mini(wanted, q.get_remaining_summon_slots())
	var points := _pick_spawn_points(q, count)
	for pt in points:
		_spawn_appear_vfx(pt)

	if not await _wait_seconds(q, bee_appear_delay):
		return

	for pt in points:
		if q.get_remaining_summon_slots() <= 0:
			break
		_spawn_bee(q, pt)

	if q.active_boss_skill == self:
		q.active_boss_skill = null
	_running = false
	skill_finished.emit()

func _spawn_bee(q: QueenBee, pos: Vector3) -> void:
	if bee_scene == null:
		push_warning("QueenSummonSkill: chưa gán bee_scene")
		return
	var bee := bee_scene.instantiate() as EnemyCharacter
	if bee == null:
		push_warning("QueenSummonSkill: gốc bee_scene không phải EnemyCharacter")
		return
	# Nhân bản EnemyData và đặt xp = 0 để ong triệu hồi không bị lợi dụng farm XP vô hạn
	if bee.data:
		var summon_data := bee.data.duplicate() as EnemyData
		summon_data.xp = 0
		summon_data.lose_range = maxf(summon_data.lose_range, 30.0)
		summon_data.leash_range = maxf(summon_data.leash_range, 35.0)
		bee.data = summon_data
	add_to_world(bee, pos)
	q.register_summon(bee)

func _spawn_call_vfx(q: QueenBee) -> void:
	_clear_call_vfx()
	if vfx_frames == null:
		return
	var s := Vfx.make_sprite(vfx_frames, &"call", vfx_pixel_size, Vector2(0, 8), true)
	s.alpha_cut = SpriteBase3D.ALPHA_CUT_DISABLED
	s.sorting_offset = -0.3
	q.add_child(s)
	s.position = Vector3(0.0, -q.hover_height + 0.05, 0.0)
	s.play(&"call")
	_call_vfx = s
	get_tree().create_timer(call_duration, false).timeout.connect(func() -> void:
		if is_instance_valid(s):
			s.queue_free()
		if _call_vfx == s:
			_call_vfx = null
	)

func _spawn_appear_vfx(pos: Vector3) -> void:
	if vfx_frames == null:
		return
	var s := Vfx.spawn_once(world(), vfx_frames, &"spawn", pos, vfx_pixel_size, Vector2(0, 6), true)
	s.alpha_cut = SpriteBase3D.ALPHA_CUT_DISABLED
	s.sorting_offset = 0.5

func _pick_spawn_points(q: QueenBee, count: int) -> Array[Vector3]:
	var pts: Array[Vector3] = []
	if count <= 0:
		return pts
	var space := q.get_world_3d().direct_space_state
	var base_angle := randf() * TAU
	var start := q.global_position + Vector3.UP * 1.0
	for i in count:
		var angle := base_angle + TAU * float(i) / float(count)
		var dir := Vector3(cos(angle), 0.0, sin(angle))
		var desired := start + dir * spawn_radius
		var wall_q := PhysicsRayQueryParameters3D.create(start, desired, world_mask, [q.get_rid()])
		var wall_hit := space.intersect_ray(wall_q)
		var xz: Vector3 = desired if wall_hit.is_empty() else ((wall_hit.position as Vector3) - dir * 0.9)

		var down_from := Vector3(xz.x, q.global_position.y + 3.0, xz.z)
		var ground_q := PhysicsRayQueryParameters3D.create(
			down_from, down_from + Vector3.DOWN * 10.0, world_mask, [q.get_rid()])
		var ground_hit := space.intersect_ray(ground_q)
		var y: float = (float(ground_hit.position.y) + 0.2) if not ground_hit.is_empty() else q.global_position.y
		pts.append(Vector3(xz.x, y, xz.z))
	return pts

func _wait_seconds(q: QueenBee, seconds: float) -> bool:
	var left := seconds
	while left > 0.0:
		await get_tree().physics_frame
		if _cancelled or not is_instance_valid(self) or not is_instance_valid(q) \
				or (q.health != null and q.health.is_dead):
			cancel()
			return false
		left -= get_physics_process_delta_time()
	return true

func _clear_call_vfx() -> void:
	if is_instance_valid(_call_vfx):
		_call_vfx.queue_free()
	_call_vfx = null
