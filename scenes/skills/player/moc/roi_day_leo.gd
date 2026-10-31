#extends SkillInstance
#
### MOC-01 Roi Dây Leo — Tấn công, đường thẳng 6 m.
### Lv1: Power 70, Chậm 25% 1,5 s (khống chế). Lv2: Power 85, giật địch về phía mình 2 m.
### Không gây trạng thái mồi ở cả hai cấp (skill "chức năng").
### TODO: quái đang bay bị kéo xuống đất 1 s (chưa có quái bay).
#
#@export var frames: SpriteFrames = preload("res://assets/vfx/moc/MOC-01/MOC-01_frames.tres")
#@export var particles: Texture2D = preload("res://assets/vfx/moc/MOC-01/MOC-01_particles.png")
#@export var slow_status: StatusData = preload("res://resources/combat/status/slow_vine.tres")
#
### Dài × rộng đường quất lấy từ SkillData.area_size (6 × 1,2 m).
### Thời điểm roi chạm tới đầu (giây sau khi quất).
#@export var hit_delay := 0.15
#
#@export_group("Lv1")
#@export var power := 70.0
#
#@export_group("Lv2")
#@export var power_lv2 := 85.0
#@export var pull_distance_lv2 := 2.0
### Địch bị giật không tới gần hơn khoảng này.
#@export var pull_min_distance := 1.2
#
### Khoảng cách pixel từ gốc dây tới đầu roi lúc vươn hết (đo trên sheet).
#const VINE_PX := 102.0
### Gốc dây trong frame 112×48: x = 4, y = 27 → offset để gốc trùng tâm node.
#const ROOT_OFFSET := Vector2(52, 3)
#
#func _cast() -> void:
	#var length := area_size().x
	#var width := area_size().y
	#var origin := get_cast_origin()
	#global_position = origin
	#var sprite := Vfx.make_sprite(frames, &"lash", length / VINE_PX, ROOT_OFFSET, false)
	#add_child(sprite)
	#orient_along_ground(sprite, aim_dir)
	#sprite.play(&"lash")
#
	#var box := BoxShape3D.new()
	#box.size = Vector3(width, 1.6, length)
	#var statuses: Array[StatusData] = [slow_status]
	#var area := make_hit_area(box, lv(power, power_lv2), statuses)
	#add_child(area)
	#area.global_position = origin + aim_dir * length * 0.5
	#area.look_at(area.global_position + aim_dir, Vector3.UP)
#
	#var hits: Array[Area3D] = []
	#area.hitted.connect(func(a: Area3D) -> void: hits.append(a))
	#await wait(hit_delay)
	#await wait_physics()
	#area.hit_once()
#
	#for a in hits:
		#var pos := a.global_position + Vector3.UP * 0.8
		#Vfx.spawn_once(get_parent(), frames, &"hit_leaves", pos, 0.035)
		#Vfx.burst(get_parent(), Vfx.particle_texture(particles, 0), pos, 5, 2.5, 0.5, 0.2)
	#if not hits.is_empty():
		#shake_camera(0.08, 0.12)
		#if sprite.animation == &"lash" and sprite.is_playing():
			#await sprite.animation_finished
		#sprite.play(&"lash_hit")
		#await sprite.animation_finished
#
	#if level >= 2 and not hits.is_empty():
		#for a in hits:
			#_pull(a.owner as Node3D)
		#sprite.play(&"pull")
	#else:
		#if sprite.animation == &"lash" and sprite.is_playing():
			#await sprite.animation_finished
		#sprite.play(&"retract")
	#await sprite.animation_finished
	#queue_free()
#
#func _pull(target: Node3D) -> void:
	#if target == null or not is_instance_valid(target):
		#return
	#var to_target := target.global_position - caster.global_position
	#to_target.y = 0.0
	#var dist := to_target.length()
	#var new_dist := maxf(dist - pull_distance_lv2, pull_min_distance)
	#if new_dist >= dist:
		#return
	#var dest := caster.global_position + to_target.normalized() * new_dist
	#dest.y = target.global_position.y
	#target.create_tween().tween_property(target, "global_position", dest, 0.15) \
		#.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
