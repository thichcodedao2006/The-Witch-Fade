class_name QueenSpitSkill
extends SkillInstance

## QBEE-02 Phóng độc:
## 1. Chạy anim spit + hiện VFX charge tại Direction/CastPoint.
## 2. Phóng đạn vòng cung (ThrowArc): Phase 1 bắn 1 quả về vị trí Player;
##    Phase 2 bắn quạt 3 quả tạo 3 vũng độc rải quanh mục tiêu.
## 3. Mỗi quả rơi xuống sinh QueenVenomPuddle (nổ splash power 16 + vũng độc 2.5 s áp poison.tres).

signal skill_finished

@export var orb_scene: PackedScene
@export var puddle_scene: PackedScene
@export var vfx_frames: SpriteFrames
@export_flags_3d_physics var world_mask := 1

@export_group("Nhịp thi triển")
@export var charge_windup := 0.37
@export var charge_windup_phase2 := 0.28
@export var follow_through := 0.26
@export var follow_through_phase2 := 0.18

@export_group("Quạt đạn Phase 2")
@export var phase2_orb_count := 3
@export var phase2_spread_degrees := 24.0
@export var min_target_distance := 3.0
@export var max_target_distance := 14.0

@export_group("VFX")
@export var vfx_pixel_size := 0.03125

var _running := false
var _cancelled := false
var _charge_vfx: AnimatedSprite3D = null

func is_running() -> bool:
	return _running

func cancel() -> void:
	_cancelled = true
	if is_instance_valid(_charge_vfx):
		_charge_vfx.queue_free()
	_charge_vfx = null
	var q := caster as QueenBee
	if q and is_instance_valid(q) and q.active_boss_skill == self:
		q.active_boss_skill = null
	_running = false

func _execute(level: int, dir: Vector3, target: Vector3) -> void:
	var q := caster as QueenBee
	if q == null or (q.health and q.health.is_dead):
		return
	var flat_dir := Vector3(dir.x, 0.0, dir.z)
	flat_dir = flat_dir.normalized() if flat_dir.length() > 0.01 else q.forward()
	_run(q, level, flat_dir, target)

func _run(q: QueenBee, level: int, flat_dir: Vector3, fallback_target: Vector3) -> void:
	_running = true
	_cancelled = false
	q.active_boss_skill = self

	q.face_direction(flat_dir)
	q.play_anim("spit")
	q.replay_animation()
	_spawn_charge_vfx(q, flat_dir)

	var windup := charge_windup_phase2 if q.phase >= 1 else charge_windup
	if not await _wait_seconds(q, windup):
		return

	# Cập nhật vị trí Player ngay khoảnh khắc phóng để đạn bám tự nhiên nhưng vẫn né được
	var aim_pos := q.target.global_position if q.has_valid_target() else fallback_target
	var to := aim_pos - q.global_position
	to.y = 0.0
	var launch_dir := to.normalized() if to.length() > 0.01 else flat_dir
	var dist := clampf(to.length(), min_target_distance, max_target_distance)
	q.face_direction(launch_dir)

	var origin := get_cast_origin(launch_dir)
	var orb_count := phase2_orb_count if q.phase >= 1 else 1
	for i in orb_count:
		var angle := deg_to_rad(phase2_spread_degrees * (i - (orb_count - 1) * 0.5))
		var orb_dir := launch_dir.rotated(Vector3.UP, angle)
		var land_pos := _resolve_landing_point(q, orb_dir, dist)
		_launch_orb(origin, land_pos, level, orb_dir)

	var tail := follow_through_phase2 if q.phase >= 1 else follow_through
	if not await _wait_seconds(q, tail):
		return

	if q.active_boss_skill == self:
		q.active_boss_skill = null
	_running = false
	skill_finished.emit()

func _launch_orb(origin: Vector3, land_pos: Vector3, level: int, dir: Vector3) -> void:
	if orb_scene == null:
		push_warning("QueenSpitSkill: chưa gán orb_scene")
		_spawn_puddle(land_pos, level, dir)
		return
	var orb := orb_scene.instantiate() as ThrowArc
	if orb == null:
		push_warning("QueenSpitSkill: gốc orb_scene không phải ThrowArc")
		return
	add_to_world(orb, origin)
	orb.landed.connect(_on_orb_landed.bind(level, dir))
	orb.launch(origin, land_pos)

func _on_orb_landed(pos: Vector3, level: int, dir: Vector3) -> void:
	if not is_instance_valid(self) or not is_instance_valid(caster):
		return
	_spawn_puddle(pos, level, dir)

func _spawn_puddle(pos: Vector3, level: int, dir: Vector3) -> void:
	if puddle_scene == null:
		push_warning("QueenSpitSkill: chưa gán puddle_scene")
		return
	spawn_entity(puddle_scene, pos, level, dir)

func _spawn_charge_vfx(q: QueenBee, flat_dir: Vector3) -> void:
	if vfx_frames == null:
		return
	var origin := get_cast_origin(flat_dir)
	var s := Vfx.spawn_once(world(), vfx_frames, &"charge", origin, vfx_pixel_size, Vector2.ZERO, true)
	s.alpha_cut = SpriteBase3D.ALPHA_CUT_DISABLED
	s.sorting_offset = 1.0
	_charge_vfx = s

## Kẹp điểm rơi trong tường hang (tránh phóng xuyên tường) và hạ chính xác xuống mặt đất.
func _resolve_landing_point(q: QueenBee, dir: Vector3, dist: float) -> Vector3:
	var space := q.get_world_3d().direct_space_state
	var start := q.global_position + Vector3.UP * 1.0
	var desired := start + dir * dist
	var wall_query := PhysicsRayQueryParameters3D.create(start, desired, world_mask, [q.get_rid()])
	var wall_hit := space.intersect_ray(wall_query)
	var xz: Vector3 = desired
	if not wall_hit.is_empty():
		xz = (wall_hit.position as Vector3) - dir * 1.2

	var down_from := Vector3(xz.x, q.global_position.y + 3.0, xz.z)
	var ground_query := PhysicsRayQueryParameters3D.create(
		down_from, down_from + Vector3.DOWN * 12.0, world_mask, [q.get_rid()])
	var ground_hit := space.intersect_ray(ground_query)
	var ground_y: float = float(ground_hit.position.y) if not ground_hit.is_empty() else q.global_position.y
	return Vector3(xz.x, ground_y, xz.z)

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
