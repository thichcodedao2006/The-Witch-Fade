class_name QueenDashSkill
extends SkillInstance

## QBEE-01 Lao chích:
## 1. Báo trước bằng làn telegraph trên đất (~0.85 s, Phase 2 rút còn 0.6 s), khóa hướng cố định.
## 2. Tắt tạm sát thương chạm thân, bật vệt streak, lao thẳng tối đa ~10 m (dừng khi đụng tường),
##    gây sát thương lao 1 lần qua Direction/DashHitArea3D + VFX hit tại Player.
## 3. Bay lùi ngược lại ~4.5 m (dừng sớm nếu đụng tường) rồi bật lại chạm thân.

signal skill_finished

@export var vfx_frames: SpriteFrames
@export_flags_3d_physics var ground_mask := 1

@export_group("Báo trước (Telegraph)")
@export var telegraph_duration := 0.85
@export var telegraph_duration_phase2 := 0.6
@export var telegraph_segments := 3
@export var telegraph_segment_spacing := 3.3

@export_group("Lao & Lùi")
@export var dash_distance := 10.0
@export var dash_speed := 24.0
@export var max_dash_time := 1.0
@export var retreat_distance := 4.5
@export var retreat_speed := 13.0
@export var max_retreat_time := 0.85

@export_group("VFX & Rung camera")
@export var vfx_pixel_size := 0.03125
@export var streak_height := 2.2
@export var hit_vfx_height := 1.4
@export var hit_shake_strength := 0.25
@export var hit_shake_duration := 0.18

var _running := false
var _cancelled := false
var _telegraphs: Array[AnimatedSprite3D] = []
var _streak_vfx: AnimatedSprite3D = null

func is_running() -> bool:
	return _running

func cancel() -> void:
	_cancelled = true
	_cleanup_vfx()
	var q := caster as QueenBee
	if q and is_instance_valid(q):
		q.clear_forced_move()
		if q.health == null or not q.health.is_dead:
			q.set_contact_hit_enabled(true)
		if q.active_boss_skill == self:
			q.active_boss_skill = null
	_running = false

func _execute(level: int, dir: Vector3, _target: Vector3) -> void:
	var q := caster as QueenBee
	if q == null or (q.health and q.health.is_dead):
		return
	var flat_dir := Vector3(dir.x, 0.0, dir.z)
	flat_dir = flat_dir.normalized() if flat_dir.length() > 0.01 else q.forward()
	_run(q, level, flat_dir)

func _run(q: QueenBee, level: int, flat_dir: Vector3) -> void:
	_running = true
	_cancelled = false
	q.active_boss_skill = self

	# --- Pha 1: Báo trước trên đất (khóa hướng) ---
	q.clear_forced_move()
	q.face_direction(flat_dir)
	q.play_anim(q.anim_idle)
	_spawn_telegraph(q, flat_dir)

	var tele_dur := telegraph_duration_phase2 if q.phase >= 1 else telegraph_duration
	if not await _wait_seconds(q, tele_dur):
		return
	_clear_telegraphs()

	# --- Pha 2: Lao thẳng về hướng đã khóa ---
	q.set_contact_hit_enabled(false)
	_setup_dash_hitbox(q, level)
	q.face_direction(flat_dir)
	q.play_anim("dash")
	q.replay_animation()
	_spawn_streak(q, flat_dir)

	var hit_landed := false
	var travelled := 0.0
	var elapsed := 0.0
	var prev_pos := q.global_position
	var dash_vel := Vector2(flat_dir.x, flat_dir.z) * dash_speed

	while travelled < dash_distance and elapsed < max_dash_time:
		q.set_forced_move(dash_vel)
		_update_streak(q, flat_dir)
		if not hit_landed and q.dash_hit_area:
			if q.dash_hit_area.hit_once() > 0:
				hit_landed = true
				_spawn_hit_vfx(q)
				get_tree().call_group(Constants.Groups.CAMERA_RIG, &"shake",
					hit_shake_strength, hit_shake_duration)

		await get_tree().physics_frame
		if _should_abort(q):
			cancel()
			return
		var dt := get_physics_process_delta_time()
		elapsed += dt
		var step := q.global_position - prev_pos
		step.y = 0.0
		travelled += step.length()
		prev_pos = q.global_position
		if elapsed > 0.08 and q.is_on_wall():
			break

	_clear_streak()
	q.clear_forced_move()

	# --- Pha 3: Bay lùi ra xa hướng ngược lại ---
	var retreat_dir := -flat_dir
	var retreat_vel := Vector2(retreat_dir.x, retreat_dir.z) * retreat_speed
	q.face_direction(flat_dir)
	q.play_anim(q.anim_run)

	var retreated := 0.0
	elapsed = 0.0
	prev_pos = q.global_position
	while retreated < retreat_distance and elapsed < max_retreat_time:
		q.set_forced_move(retreat_vel)
		await get_tree().physics_frame
		if _should_abort(q):
			cancel()
			return
		var dt := get_physics_process_delta_time()
		elapsed += dt
		var step := q.global_position - prev_pos
		step.y = 0.0
		retreated += step.length()
		prev_pos = q.global_position
		if elapsed > 0.08 and q.is_on_wall():
			break

	q.clear_forced_move()
	if q.health == null or not q.health.is_dead:
		q.set_contact_hit_enabled(true)
	if q.active_boss_skill == self:
		q.active_boss_skill = null
	_running = false
	skill_finished.emit()

# =================== Nội bộ ===================

func _setup_dash_hitbox(q: QueenBee, level: int) -> void:
	var area := q.dash_hit_area
	if area == null:
		push_warning("QueenDashSkill: không tìm thấy Direction/DashHitArea3D trên %s" % q.name)
		return
	area.auto_hit_on_enter = false
	area.collision_layer = 0
	area.collision_mask = q.target_hurt_mask
	area.power = data.get_power(level)
	area.element = data.element
	area.knockback_force = data.get_knockback(level)
	area.knockup_force = data.get_knockup(level)
	area.source = q
	area.skill_id = data.id

func _spawn_telegraph(q: QueenBee, flat_dir: Vector3) -> void:
	_clear_telegraphs()
	if vfx_frames == null:
		return
	var ground_y := _probe_ground_y(q, q.global_position)
	var base_pos := Vector3(q.global_position.x, ground_y + 0.06, q.global_position.z)
	for i in telegraph_segments:
		var seg_pos := base_pos + flat_dir * (i * telegraph_segment_spacing)
		var s := Vfx.make_sprite(vfx_frames, &"telegraph", vfx_pixel_size, Vector2(56, 0), false)
		s.alpha_cut = SpriteBase3D.ALPHA_CUT_DISABLED
		s.sorting_offset = -0.2
		world().add_child(s)
		Orient.face_along_ground(s, seg_pos, flat_dir, 0.2)
		s.play(&"telegraph")
		_telegraphs.append(s)

func _spawn_streak(q: QueenBee, flat_dir: Vector3) -> void:
	_clear_streak()
	if vfx_frames == null:
		return
	var s := Vfx.make_sprite(vfx_frames, &"streak", vfx_pixel_size, Vector2(-40, 0), false)
	s.alpha_cut = SpriteBase3D.ALPHA_CUT_DISABLED
	s.sorting_offset = 0.6
	world().add_child(s)
	_streak_vfx = s
	_update_streak(q, flat_dir)
	s.play(&"streak")

func _update_streak(q: QueenBee, flat_dir: Vector3) -> void:
	if _streak_vfx == null or not is_instance_valid(_streak_vfx):
		return
	var origin := q.global_position + Vector3.UP * streak_height
	Orient.face_screen(_streak_vfx, origin, flat_dir, 0.3)

func _spawn_hit_vfx(q: QueenBee) -> void:
	if vfx_frames == null:
		return
	var pos := q.target.global_position if q.has_valid_target() else q.global_position
	var s := Vfx.spawn_once(world(), vfx_frames, &"hit", pos + Vector3.UP * hit_vfx_height,
		vfx_pixel_size, Vector2.ZERO, true)
	s.alpha_cut = SpriteBase3D.ALPHA_CUT_DISABLED
	s.sorting_offset = 1.0

func _probe_ground_y(q: QueenBee, pos: Vector3) -> float:
	var from := Vector3(pos.x, pos.y + 1.5, pos.z)
	var query := PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * 10.0, ground_mask, [q.get_rid()])
	var hit := q.get_world_3d().direct_space_state.intersect_ray(query)
	return float(hit.position.y) if not hit.is_empty() else pos.y

func _wait_seconds(q: QueenBee, seconds: float) -> bool:
	var left := seconds
	while left > 0.0:
		await get_tree().physics_frame
		if _should_abort(q):
			cancel()
			return false
		left -= get_physics_process_delta_time()
	return true

func _should_abort(q: QueenBee) -> bool:
	return _cancelled or not is_instance_valid(self) or not is_instance_valid(q) \
		or (q.health != null and q.health.is_dead)

func _clear_telegraphs() -> void:
	for s in _telegraphs:
		if is_instance_valid(s):
			s.queue_free()
	_telegraphs.clear()

func _clear_streak() -> void:
	if is_instance_valid(_streak_vfx):
		_streak_vfx.queue_free()
	_streak_vfx = null

func _cleanup_vfx() -> void:
	_clear_telegraphs()
	_clear_streak()
