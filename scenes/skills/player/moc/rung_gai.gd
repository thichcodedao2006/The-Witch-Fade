#extends SkillInstance
#
### MOC-09 Rừng Gai Trỗi Dậy — Tối thượng (chỉ Lv2).
### Đường 10 × 2 m, trễ 0,5 s (bụi báo trước dọc đường). Cột rễ trồi lần lượt gần → xa:
### Power 240, Trói 2 s, 3 Gai. Cái giá: người dùng đứng yên (SkillData.cast_lock).
### Mọi hướng dùng chung cột rễ billboard đặt dọc theo aim_dir.
#
#@export var frames: SpriteFrames = preload("res://assets/vfx/moc/MOC-09/MOC-09_frames.tres")
#@export var particles: Texture2D = preload("res://assets/vfx/moc/MOC-09/MOC-09_particles.png")
#@export var root_status: StatusData = preload("res://resources/combat/status/root.tres")
#@export var thorn_status: StatusData = preload("res://resources/combat/status/thorn.tres")
#
#@export var power := 240.0
#@export var delay := 0.5
#@export var root_time := 2.0
#@export var thorn_stacks := 3
### Thời gian rễ trồi hết đường.
#@export var rise_time := 0.5
### Rễ đứng lại trước khi rút xuống.
#@export var stand_time := 2.0
### Khoảng cách giữa các cột dọc theo đường.
#@export var pillar_spacing := 2.0
### Kích thước pixel của cột (bằng tỉ lệ cũ: 10 m / 229 px).
#@export var pillar_pixel_size := 0.0437
#
#const PILLAR_FOOT := Vector2(0, 60)     # chân frame 80×136 ở hàng 128
#
#var length := 10.0
#var width := 2.0
#var _pillars: Array[AnimatedSprite3D] = []
#
#func _cast() -> void:
	#length = area_size().x
	#width = area_size().y
	#var start := get_cast_origin()
	#start.y = caster.global_position.y
	#global_position = start
	#var mid := start + aim_dir * length * 0.5
#
	## --- Báo trước: bụi đất bốc lên tại vị trí từng cột ---
	#for d in _pillar_distances():
		#Vfx.burst(self, Vfx.particle_texture(particles, 3), start + aim_dir * d + Vector3.UP * 0.1,
			#4, 1.5, 0.4, 0.2)
#
	#var statuses: Array[StatusData] = [SkillInstance.with_duration(root_status, root_time)]
	#statuses.append_array(SkillInstance.repeat_status(thorn_status, thorn_stacks))
	#var box := BoxShape3D.new()
	#box.size = Vector3(width, 3.0, length)
	#var area := make_hit_area(box, power, statuses)
	#add_child(area)
	#area.global_position = mid + Vector3.UP * 1.5
	#area.look_at(area.global_position + aim_dir, Vector3.UP)
#
	#await wait(delay)
	#if not is_inside_tree() or not is_instance_valid(caster):
		#queue_free()
		#return
#
	## --- Thi triển: cột rễ trồi gần → xa ---
	#_spawn_pillars(start)
	#shake_camera(0.25, rise_time + 0.3)
#
	#await wait_physics()
	#var targets := area.get_overlapping_areas()
	#targets.sort_custom(func(a: Area3D, b: Area3D) -> bool: return _along(a) < _along(b))
	#var elapsed := 0.0
	#for t in targets:
		#if not is_instance_valid(t):
			#continue
		#var at := clampf(_along(t) / length, 0.0, 1.0) * rise_time
		#if at > elapsed:
			#await wait(at - elapsed)
			#elapsed = at
		#if is_instance_valid(t) and area.hit(t):
			#var pos := t.global_position + Vector3.UP * 0.5
			#Vfx.burst(self, Vfx.particle_texture(particles, 3), pos, 10, 5.0, 0.6, 0.25)
			#Vfx.burst(self, Vfx.particle_texture(particles, 1), pos + Vector3.UP, 4, 2.0, 0.6, 0.2)
	#if rise_time > elapsed:
		#await wait(rise_time - elapsed)
#
	## --- Dư âm: đứng lại rồi rút xuống ---
	#await wait(stand_time)
	#for p in _pillars:
		#if is_instance_valid(p):
			#p.play_backwards(&"pillar")
	#await wait(Vfx.anim_length(frames, &"pillar"))
	#queue_free()
#
#func _pillar_distances() -> Array[float]:
	#var out: Array[float] = []
	#var d := pillar_spacing * 0.5
	#while d < length:
		#out.append(d)
		#d += pillar_spacing
	#return out
#
#func _spawn_pillars(start: Vector3) -> void:
	#var dists := _pillar_distances()
	#for i in dists.size():
		#var pos := start + aim_dir * dists[i]
		#var t := dists[i] / length * rise_time
		#get_tree().create_timer(t, false, true).timeout.connect(_spawn_pillar.bind(pos, i))
#
#func _spawn_pillar(pos: Vector3, index: int) -> void:
	#if not is_inside_tree():
		#return
	#var p := Vfx.spawn(self, frames, &"pillar", pos, pillar_pixel_size, PILLAR_FOOT)
	#p.flip_h = index % 2 == 1
	#_pillars.append(p)
#
### Khoảng cách dọc theo đường từ người dùng tới vùng a.
#func _along(a: Area3D) -> float:
	#return (a.global_position - global_position).dot(aim_dir)
