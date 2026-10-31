#extends SkillInstance
#
### MOC-00 Lá Phi Đao — đòn nền hệ Mộc.
### Quạt 3 lá bay thẳng 7 m, mỗi lá Power 9. Mỗi loạt 20% đặt 1 Gai lên mục tiêu trúng.
### Đòn nền không kích hoạt phản ứng.
#
#@export var frames: SpriteFrames = preload("res://assets/vfx/moc/MOC-00/MOC-00_frames.tres")
#@export var particles: Texture2D = preload("res://assets/vfx/moc/MOC-00/MOC-00_particles.png")
#@export var thorn_status: StatusData = preload("res://resources/combat/status/thorn.tres")
#
#@export var leaf_count := 3
#@export var spread_degrees := 15.0
#@export var range_m := 7.0
#@export var speed := 18.0
#@export var power := 9.0
#@export_range(0.0, 1.0) var thorn_chance := 0.2
#@export var leaf_pixel_size := 0.03
#
#func _cast() -> void:
	#var world := get_parent()
	#var origin := get_cast_origin()
	#Vfx.spawn_once(world, frames, &"cast", origin, leaf_pixel_size)
#
	## Mỗi loạt chỉ đặt tối đa 1 Gai: một lá ngẫu nhiên mang Gai.
	#var thorn_leaf := randi() % leaf_count if randf() < thorn_chance else -1
#
	#for i in leaf_count:
		#var angle := deg_to_rad(spread_degrees * (i - (leaf_count - 1) * 0.5))
		#var dir := aim_dir.rotated(Vector3.UP, angle)
		#var leaf := Projectile3D.new()
		#leaf.collision_mask = ENEMY_HURT_MASK
		#leaf.power = power
		#leaf.element = data.element
		#if i == thorn_leaf:
			#leaf.statuses_on_hit = [thorn_status]
		#leaf.can_trigger_reaction = false          # đòn nền
		#leaf.source = caster
		#leaf.skill_id = data.id
		#leaf.velocity = dir * speed
		#leaf.max_distance = range_m
		#leaf.frames = frames
		#leaf.sprite_pixel_size = leaf_pixel_size
		#leaf.hit_particle = Vfx.particle_texture(particles, 0)
		#var shape := CollisionShape3D.new()
		#var sphere := SphereShape3D.new()
		#sphere.radius = 0.35
		#shape.shape = sphere
		#leaf.add_child(shape)
		#world.add_child(leaf)
		#leaf.global_position = origin
	#queue_free()
