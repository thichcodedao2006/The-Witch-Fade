#extends SkillInstance
#
### MOC-04 Bãi Gai — Bẫy / Vùng. Ném hạt gai, tạo bãi 1,5 m tồn tại 20 s.
### Địch bước vào: gai đâm lên, Power 50, Chậm 40% 2 s. Bãi tự nạp lại sau rearm_time [Giả định].
### Lv1: tối đa 2 bãi. Lv2: Power 60, tối đa 3 bãi, mỗi lần kích hoạt cắm 2 Gai.
#
#const GROUP := &"moc04_trap"
#
#@export var frames: SpriteFrames = preload("res://assets/vfx/moc/MOC-04/MOC-04_frames.tres")
#@export var particles: Texture2D = preload("res://assets/vfx/moc/MOC-04/MOC-04_particles.png")
#@export var slow_status: StatusData = preload("res://resources/combat/status/slow_spikes.tres")
#@export var thorn_status: StatusData = preload("res://resources/combat/status/thorn.tres")
#
### Bán kính bãi lấy từ SkillData.area_size (1,5 m).
#@export var lifetime := 20.0
#@export var rearm_time := 1.0
#@export var throw_time := 0.25
#
#@export_group("Lv1")
#@export var power := 50.0
#@export var max_traps := 2
#
#@export_group("Lv2")
#@export var power_lv2 := 60.0
#@export var max_traps_lv2 := 3
#@export var thorn_stacks_lv2 := 2
#
### Vòng bãi trong frame 80×48 rộng 52 px; chân sprite ở hàng 46.
#const RING_PX := 52.0
#const FOOT_OFFSET := Vector2(0, 22)
#
#var spawn_order := 0
#var _armed := false
#var _expired := false
#var _sprite: AnimatedSprite3D
#var _area: HitArea3D
#var _rearm: Timer
#static var _counter := 0
#
#func _cast() -> void:
	#_counter += 1
	#spawn_order = _counter
	#add_to_group(GROUP)
	#_enforce_limit(lv(max_traps, max_traps_lv2))
#
	#var hand := caster.global_position + Vector3.UP * 0.8
	#Vfx.spawn_once(get_parent(), frames, &"throw", hand, 0.035)
#
	#var statuses: Array[StatusData] = [slow_status]
	#if level >= 2:
		#statuses.append_array(SkillInstance.repeat_status(thorn_status, thorn_stacks_lv2))
	#var radius := area_size().x
	#var cyl := CylinderShape3D.new()
	#cyl.radius = radius
	#cyl.height = 2.0
	#_area = make_hit_area(cyl, lv(power, power_lv2), statuses)
	#_area.position = Vector3.UP
	#add_child(_area)
#
	#_rearm = _make_timer(rearm_time, _arm)
	#_make_timer(lifetime, _expire).start()
#
	#await wait(throw_time)
	#_sprite = Vfx.spawn(self, frames, &"place", global_position, 2.0 * radius / RING_PX, FOOT_OFFSET)
	#await _sprite.animation_finished
	#_sprite.play(&"idle")
	#_area.area_entered.connect(func(_a: Area3D) -> void: _trigger())
	#_arm()
#
#func _arm() -> void:
	#if _expired:
		#return
	#_armed = true
	#if _area.has_overlapping_areas():
		#_trigger()
#
#func _trigger() -> void:
	#if not _armed or _expired:
		#return
	#_armed = false
	#_sprite.play(&"trigger")
	#Vfx.burst(self, Vfx.particle_texture(particles, 0), global_position + Vector3.UP * 0.3, 8, 4.0, 0.4, 0.2)
	#if _area.hit_once() > 0:
		#shake_camera(0.05, 0.08)
	#_rearm.start()
	#await _sprite.animation_finished
	#if _sprite.animation == &"trigger":
		#_sprite.play(&"idle")
#
#func _expire() -> void:
	#_expired = true
	#_armed = false
	#_rearm.stop()
	#_area.set_deferred("monitoring", false)
	#if _sprite == null:
		#queue_free()
		#return
	#_sprite.play_backwards(&"place")
	#await _sprite.animation_finished
	#queue_free()
#
### Giữ tối đa n bãi của cùng người đặt: bãi cũ nhất biến mất.
#func _enforce_limit(n: int) -> void:
	#var mine: Array = []
	#for t in get_tree().get_nodes_in_group(GROUP):
		#if t != self and t.caster == caster and not t.is_queued_for_deletion():
			#mine.append(t)
	#mine.sort_custom(func(a, b) -> bool: return a.spawn_order < b.spawn_order)
	#while mine.size() >= n:
		#mine.pop_front().queue_free()
#
#func _make_timer(seconds: float, callback: Callable) -> Timer:
	#var t := Timer.new()
	#t.one_shot = true
	#t.wait_time = seconds
	#t.process_callback = Timer.TIMER_PROCESS_PHYSICS
	#t.timeout.connect(callback)
	#add_child(t)
	#return t
