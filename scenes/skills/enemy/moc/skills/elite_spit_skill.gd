class_name EliteSpitSkill
extends SkillInstance

## Đòn phóng độc tầm xa của Ong Tinh Anh (làm quen cơ chế vũng độc trước khi gặp Ong Chúa).
## Phóng 1 quả cầu độc vòng cung tới vị trí mục tiêu; khi chạm đất nổ và để lại vũng độc ngắn.

@export var orb_scene: PackedScene
@export var puddle_scene: PackedScene
@export var vfx_frames: SpriteFrames
@export_flags_3d_physics var world_mask := 1
@export var min_target_distance := 2.6
@export var max_target_distance := 10.5
@export var vfx_pixel_size := 0.025


func _execute(level: int, dir: Vector3, target: Vector3) -> void:
	var e := caster as EnemyCharacter
	if e == null or (e.health and e.health.is_dead):
		return

	var aim_pos := e.target.global_position if e.has_valid_target() else target
	var to := aim_pos - e.global_position
	to.y = 0.0
	var launch_dir := to.normalized() if to.length() > 0.01 else Vector3(dir.x, 0.0, dir.z).normalized()
	if launch_dir.length() < 0.01:
		launch_dir = e.forward()

	var dist := clampf(to.length(), min_target_distance, max_target_distance)
	var origin := get_cast_origin(launch_dir)
	var land_pos := _resolve_landing_point(e, launch_dir, dist)

	if vfx_frames != null:
		var s := Vfx.spawn_once(world(), vfx_frames, &"charge", origin, vfx_pixel_size, Vector2.ZERO, true)
		if s:
			s.alpha_cut = SpriteBase3D.ALPHA_CUT_DISABLED
			s.sorting_offset = 1.0

	if orb_scene == null:
		_spawn_puddle(land_pos, level, launch_dir)
		return

	var orb := orb_scene.instantiate() as ThrowArc
	if orb == null:
		_spawn_puddle(land_pos, level, launch_dir)
		return
	add_to_world(orb, origin)
	orb.landed.connect(_on_orb_landed.bind(level, launch_dir))
	orb.launch(origin, land_pos)


func _on_orb_landed(pos: Vector3, level: int, dir: Vector3) -> void:
	if not is_instance_valid(self) or not is_instance_valid(caster):
		return
	_spawn_puddle(pos, level, dir)


func _spawn_puddle(pos: Vector3, level: int, dir: Vector3) -> void:
	if puddle_scene == null:
		return
	spawn_entity(puddle_scene, pos, level, dir)


func _resolve_landing_point(e: EnemyCharacter, dir: Vector3, dist: float) -> Vector3:
	var space := e.get_world_3d().direct_space_state
	var start := e.global_position + Vector3.UP * 1.0
	var desired := start + dir * dist
	var wall_query := PhysicsRayQueryParameters3D.create(start, desired, world_mask, [e.get_rid()])
	var wall_hit := space.intersect_ray(wall_query)
	var xz: Vector3 = desired
	if not wall_hit.is_empty():
		xz = (wall_hit.position as Vector3) - dir * 1.0

	var down_from := Vector3(xz.x, e.global_position.y + 3.0, xz.z)
	var ground_query := PhysicsRayQueryParameters3D.create(
		down_from, down_from + Vector3.DOWN * 12.0, world_mask, [e.get_rid()])
	var ground_hit := space.intersect_ray(ground_query)
	var ground_y: float = float(ground_hit.position.y) if not ground_hit.is_empty() else e.global_position.y
	return Vector3(xz.x, ground_y, xz.z)
