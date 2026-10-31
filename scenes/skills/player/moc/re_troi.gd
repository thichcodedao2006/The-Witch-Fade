#extends SkillInstance
#
### MOC-02 Rễ Trói — Khống chế, vòng trên đất, tầm 8 m, trễ 0,6 s có vòng báo.
### Lv1: vòng 2 m, Power 40, Trói 1,5 s. Lv2: vòng 2,5 m, Trói 1,8 s, thêm Ký Sinh (mồi Bùng Cháy).
#
#@export var frames: SpriteFrames = preload("res://assets/vfx/moc/MOC-02/MOC-02_frames.tres")
#@export var particles: Texture2D = preload("res://assets/vfx/moc/MOC-02/MOC-02_particles.png")
#@export var root_status: StatusData = preload("res://resources/combat/status/root.tres")
#@export var leech_status: StatusData = preload("res://resources/combat/status/leech.tres")
#
#@export var power := 40.0
### Thời gian vòng báo trước khi rễ trồi lên.
#@export var delay := 0.6
#
### Bán kính vòng lấy từ SkillData.area_size (Lv1 2 m, Lv2 2,5 m).
#
#@export_group("Lv1")
#@export var root_time := 1.5
#
#@export_group("Lv2")
#@export var root_time_lv2 := 1.8
#
### Vòng báo trong frame 80×56 rộng 56 px; chân sprite ở hàng 53.
#const RING_PX := 56.0
#const FOOT_OFFSET := Vector2(0, 25)
#
#func _cast() -> void:
	#var r := area_size().x
	#var hold: float = lv(root_time, root_time_lv2)
	#var sprite := Vfx.spawn(self, frames, &"telegraph", global_position, 2.0 * r / RING_PX, FOOT_OFFSET)
	#var statuses: Array[StatusData] = [SkillInstance.with_duration(root_status, hold)]
	#if level >= 2:
		#statuses.append(leech_status)
	#var cyl := CylinderShape3D.new()
	#cyl.radius = r
	#cyl.height = 2.0
	#var area := make_hit_area(cyl, power, statuses)
	#add_child(area)
	#area.position = Vector3.UP
#
	#await wait(delay)
	#sprite.play(&"rise")
	#Vfx.burst(self, Vfx.particle_texture(particles, 0), global_position + Vector3.UP * 0.2, 12, 4.0, 0.5, 0.25)
	#await wait_physics()
	#if area.hit_once() > 0:
		#shake_camera(0.06, 0.1)
	#await sprite.animation_finished
#
	#sprite.play(&"leech" if level >= 2 else &"hold")
	#await wait(hold)
	#sprite.play(&"wither")
	#Vfx.burst(self, Vfx.particle_texture(particles, 1), global_position + Vector3.UP * 0.5, 6, 2.0, 0.5, 0.2)
	#await sprite.animation_finished
	#queue_free()
