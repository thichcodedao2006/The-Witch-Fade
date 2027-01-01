class_name QueenSpikeLanding
extends Node3D
## Gai ong chúa hết tầm: cắm nghiêng xuống đất rồi tan, kèm vòng sóng nhỏ, tia lửa, mảnh vụn; gai độc thêm vết độc bốc bọt.
## Mỗi lần cần 5–6 hình và chùm hạt; tạo mới hết mất 5–8 ms trên Samsung A51, bão gai rơi 12 viên gần như cùng lúc. Nên cả bộ nằm
## trong kho (PoolManager), tan xong thì về kho chờ viên sau.

var kind := &"poison"
var _stuck: AnimatedSprite3D
var _flat: Array[AnimatedSprite3D] = []
var _bits: Array[CPUParticles3D] = []
var _tween: Tween


static func play(parent: Node, pos: Vector3, dir: Vector3, what: StringName, big: bool) -> QueenSpikeLanding:
	var n := PoolManager.acquire_custom("queen_spike_landing_" + str(what), func() -> Node:
		var l := QueenSpikeLanding.new()
		l.kind = what
		return l, parent, pos) as QueenSpikeLanding
	if n:
		n._start(dir, big)
	return n


func _ready() -> void:
	_stuck = QueenFx.make(StringName("fx_spike_stuck_" + str(kind)))
	add_child(_stuck)
	_add_flat(StringName("fx_shockwave_" + str(kind)), 20.0 * QueenFx.PX, &"fx_shockwave")
	# Spec "hết tầm": vòng sóng r 20 px, 5 tia, 4 mảnh (gai độc: mảnh độc + vết độc nhỏ bốc bọt).
	var col := Color(1.0, 0.8, 0.3) if kind == &"honey" else Color(0.75, 0.45, 1.0)
	_add_bits(&"p_spark_streak", 5, 4.0, 0.25, 0.0, 1.0, col, 80.0)
	_add_bits(StringName("p_shard_" + ("chitin" if kind == &"honey" else "poison")), 4, 2.5, 0.8, -18.0, 1.1, Color.WHITE, 70.0)
	if kind == &"poison":
		_add_flat(&"fx_poison_wake", 0.5, &"fx_poison_wake")
		_add_bits(&"p_droplet_poison", 5, 3.0, 0.5, -14.0, 1.5, Color.WHITE, 70.0)


func _add_flat(anim: StringName, radius: float, base: StringName) -> void:
	var s := QueenFx.make(anim, true)
	add_child(s)
	QueenFx.lay_flat(s, global_position, radius, base)
	s.animation_finished.connect(s.hide)
	_flat.append(s)


func _add_bits(anim: StringName, amount: int, speed: float, life: float, gravity: float, size: float, tint: Color, spread: float) -> void:
	var p := QueenFx.new_burst(anim, amount, speed, life, gravity, size, tint, spread)
	p.emitting = false
	add_child(p)
	p.position = Vector3.UP * 0.2
	_bits.append(p)


func _start(dir: Vector3, big: bool) -> void:
	var fade := 0.7 if big else 0.48
	_stuck.scale = Vector3.ONE * (1.8 if big else 1.4)
	var cam := get_viewport().get_camera_3d()
	_stuck.flip_h = cam != null and dir.dot(cam.global_basis.x) < 0.0
	_stuck.modulate.a = 1.0
	_stuck.stop()
	var longest := 0.12 + fade
	for s in _flat:
		s.show()
		s.stop()
		s.play(s.animation)
		longest = maxf(longest, Vfx.anim_length(QueenFx.FRAMES, s.animation))
	for p in _bits:
		p.restart()
		p.emitting = true
		longest = maxf(longest, p.lifetime)
	if _tween:
		_tween.kill()
	_tween = create_tween()
	_tween.tween_interval(0.12)
	_tween.tween_callback(_stuck.play.bind(_stuck.animation))
	_tween.tween_property(_stuck, "modulate:a", 0.0, fade)
	_tween.tween_interval(maxf(longest - 0.12 - fade, 0.0) + 0.1)
	_tween.tween_callback(PoolManager.release.bind(self))
