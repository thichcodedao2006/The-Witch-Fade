# res://scenes/skills/player/moc/instances/spore_field.gd
class_name SporeField
extends SkillEntity

## Vùng bào tử MOC-07 quanh chân người chơi. SporeSleepSkill sinh ra lúc hai tay áp vào nhau
## và gọi fade() khi hết tư thế.
## - Vòng mở dần trong open_time. Kẻ địch có HurtArea nằm trong bán kính hiện tại và thấp hơn
##   field_height (kể cả quái bay) bị Ngủ, kèm sleep_hit. Mỗi quái chỉ tung kháng một lần.
## - Đạn của quái (Projectile3D) bay vào vùng bị chặn.
## - Hình: decal zone_open → zone → zone_fade; nấm 2 vòng (grow → idle ⇄ puff → wither) phun
##   spore_puff; sương thấp 2 vòng xoay ngược chiều; cột sương cao dọc mép, mờ / ẩn ở cung phía
##   camera để không che người chơi; hạt bào tử bốc lên tới khoảng 2,5 m.
##   <SporeField>
##   └── SleepArea (Area3D) / CollisionShape3D   hình trụ, code tự đặt bán kính và chiều cao

@export var spore_frames: SpriteFrames
@export var ground_frames: SpriteFrames

@export_group("Kích thước ảnh")
## Billboard (nấm, sương, bào tử, sleep_hit): 40 px / m.
@export var billboard_pixel_size := 0.025
## Decal vẽ cho bán kính ground_drawn_radius ở pixel_size này; tự phóng theo bán kính thật.
@export var ground_pixel_size := 0.03125
@export var ground_drawn_radius := 2.5
@export var ground_height := 0.03

@export_group("Mở / tan")
## Vòng ru ngủ mở từ tâm ra mép trong chừng này giây.
@export var open_time := 0.3
## Sau fade(): chờ chừng này giây (nấm héo, sương tan) rồi xóa.
@export var fade_time := 0.8

@export_group("Nấm [Lv1, Lv2]")
@export var inner_mushrooms := PackedInt32Array([5, 6])
@export var outer_mushrooms := PackedInt32Array([7, 9])
## Mỗi cây phun bào tử sau chừng này giây (lệch thêm tới 0,08 s).
@export var puff_interval := 0.42

@export_group("Sương [Lv1, Lv2]")
@export var outer_mists := PackedInt32Array([18, 22])
@export var inner_mists := PackedInt32Array([7, 9])
@export var columns := PackedInt32Array([16, 18])
## Tốc độ xoay vòng ngoài (rad/s); vòng trong xoay ngược, nhanh hơn 30%.
@export var spin_speed := 0.22
@export var mist_alpha := 0.9
@export var inner_mist_alpha := 0.6
@export var column_alpha := 0.8

@export_group("Hạt bào tử")
## Số hạt cho bán kính 2,5 m (tự tăng theo diện tích).
@export var mote_amount := 90
@export var mote_lifetime := 1.6

@onready var _sleep_area: Area3D = $SleepArea

var _active := false
var _fading := false
var _opened_at := 0.0
var _radius := 2.5
var _height := 2.6
var _sleep: StatusData
var _rolled: Dictionary = {}                 # instance_id vùng nhận đòn đã kháng thành công → true
var _ground: AnimatedSprite3D
var _mushrooms: Array[Dictionary] = []
var _mists: Array[AnimatedSprite3D] = []     # sương thấp + cột (meta kind, v, alpha)
var _cols: Array[AnimatedSprite3D] = []
var _orbit_out: Node3D
var _orbit_in: Node3D
var _motes: CPUParticles3D

func _ready() -> void:
	var d := data as SporeSleepSkillData
	var size := area_size()
	_radius = size.x if size.x > 0.0 else 2.5
	_height = d.field_height if d else 2.6
	_sleep = d.get_sleep_status(level) if d else null
	_setup_sleep_area()
	_spawn_ground()
	_spawn_mushrooms()
	_spawn_mists()
	_spawn_motes()
	_opened_at = _now()
	_active = true

func _physics_process(delta: float) -> void:
	if _active:
		var t := (_now() - _opened_at) / maxf(open_time, 0.01)
		var r := _radius * clampf(t, 0.15, 1.0)
		_sleep_targets(r)
		_block_projectiles(r)
	_update_mushrooms()
	_update_orbits(delta)

## Hết tư thế: thôi ru ngủ, nấm héo, sương tan, rồi tự xóa.
func fade() -> void:
	if _fading:
		return
	_fading = true
	_active = false
	if _ground:
		_ground.play(&"zone_fade")
	for m in _mushrooms:
		m.started = true                         # cây chưa kịp mọc thì thôi
		var s: AnimatedSprite3D = m.s
		if s.visible:
			s.play(StringName("wither_" + m.v))
	for s in _mists:
		if s.visible:
			s.play(StringName("%s_out_%s" % [s.get_meta(&"kind"), s.get_meta(&"v")]))
	if _motes:
		_motes.emitting = false
	await wait(fade_time)
	queue_free()

# =================== Ru ngủ, chặn đạn ===================

func _setup_sleep_area() -> void:
	_sleep_area.collision_layer = 0
	_sleep_area.collision_mask = caster.target_hurt_mask if is_instance_valid(caster) else 16
	_sleep_area.monitoring = true
	_sleep_area.monitorable = false
	var cs := _sleep_area.get_node("CollisionShape3D") as CollisionShape3D
	var cyl := CylinderShape3D.new()
	cyl.radius = _radius
	cyl.height = _height
	cs.shape = cyl
	cs.position = Vector3.UP * _height * 0.5

func _sleep_targets(r: float) -> void:
	if _sleep == null:
		return
	for a in _sleep_area.get_overlapping_areas():
		var hurt := a as HurtArea3D
		if hurt == null or hurt.status == null or hurt.owner == null or hurt.owner == caster:
			continue
		if not hurt.owner.is_in_group(Constants.Groups.ENEMY):
			continue
		if (hurt.health and hurt.health.is_dead) or hurt.status.has_status(_sleep.id):
			continue
		if _flat_dist(hurt.global_position) > r:
			continue
		var key := hurt.get_instance_id()
		if _rolled.has(key):
			continue
		if hurt.status.resists(_sleep.id):
			_rolled[key] = true                  # kháng thành công: không tung lại mỗi frame
			continue
		hurt.status.apply(_sleep, caster)
		if hurt.status.has_status(_sleep.id):     # không bị miễn (vừa tỉnh, boss IMMUNE…)
			_spawn_once(&"sleep_hit", hurt.global_position, 0.0, 1.0)

func _block_projectiles(r: float) -> void:
	for n in get_tree().get_nodes_in_group(Projectile3D.GROUP):
		var p := n as Projectile3D
		if p == null or not is_instance_valid(p):
			continue
		var src := p.get_source()
		if src == null or src == caster or not src.is_in_group(Constants.Groups.ENEMY):
			continue
		var h := p.global_position.y - global_position.y
		if h < -0.5 or h > _height or _flat_dist(p.global_position) > r:
			continue
		_spawn_once(&"sleep_hit", p.global_position, 0.0, 0.6)
		p.block()

# =================== Decal ===================

func _spawn_ground() -> void:
	if ground_frames == null:
		return
	_ground = Vfx.make_sprite(ground_frames, &"zone_open",
		ground_pixel_size * _radius / ground_drawn_radius, Vector2.ZERO, false)
	_ground.axis = Vector3.AXIS_Y                 # nằm phẳng trên mặt đất (như Bed của Bãi Gai)
	add_child(_ground)
	_ground.position = Vector3.UP * ground_height
	_ground.animation_finished.connect(_on_ground_done)
	_ground.play(&"zone_open")

func _on_ground_done() -> void:
	if _ground.animation == &"zone_open" and not _fading:
		_ground.play(&"zone")

# =================== Nấm ===================

func _spawn_mushrooms() -> void:
	if spore_frames == null:
		return
	var k := _radius / 2.5
	var n_in := _per_level(inner_mushrooms)
	for i in n_in:
		var a := float(i) / n_in * TAU + 0.35 + randf() * 0.4
		_add_mushroom(a, (0.85 + randf() * 0.25) * k, "abc"[i % 3], 1.0, randf() * 0.12)
	var n_out := _per_level(outer_mushrooms)
	for i in n_out:
		var a := float(i) / n_out * TAU + randf() * 0.5
		_add_mushroom(a, _radius * (0.72 + randf() * 0.16), "cab"[i % 3], 0.72, 0.04 + randf() * 0.12)

## Ô 40×52, gốc nấm ở hàng 48: đẩy hình lên 22 px cho gốc trùng node.
func _add_mushroom(angle: float, r: float, v: String, sc: float, delay: float) -> void:
	var s := Vfx.make_sprite(spore_frames, StringName("grow_" + v), billboard_pixel_size * sc, Vector2(0, 22))
	s.visible = false
	add_child(s)
	s.position = Vector3(cos(angle) * r, 0.0, sin(angle) * r)
	var m := {s = s, v = v, sc = sc, started = false, t = _now() + delay,
		cap = (0.6 if v == "a" else 0.36) * sc}
	s.animation_finished.connect(_on_mushroom_done.bind(m))
	_mushrooms.append(m)

func _update_mushrooms() -> void:
	var now := _now()
	for m in _mushrooms:
		var s: AnimatedSprite3D = m.s
		if not m.started:
			if now >= m.t and _active:
				m.started = true
				s.visible = true
				s.play(StringName("grow_" + m.v))
				m.t = now + 0.375 + randf() * puff_interval
			continue
		if _active and now >= m.t and s.animation == StringName("idle_" + m.v):
			s.play(StringName("puff_" + m.v))
			m.t = now + puff_interval + randf() * 0.08
			_spawn_once(&"spore_puff", s.global_position + Vector3.UP * m.cap, 12.0, m.sc)

func _on_mushroom_done(m: Dictionary) -> void:
	var s: AnimatedSprite3D = m.s
	var a := String(s.animation)
	if a.begins_with("grow_") or a.begins_with("puff_"):
		s.play(StringName("idle_" + m.v))
	elif a.begins_with("wither_"):
		s.visible = false

# =================== Sương ===================

func _spawn_mists() -> void:
	if spore_frames == null:
		return
	_orbit_out = Node3D.new()
	add_child(_orbit_out)
	_orbit_in = Node3D.new()
	add_child(_orbit_in)
	var n := _per_level(outer_mists)
	for i in n:
		_add_mist(_orbit_out, "mist", float(i) / n * TAU + randf() * 0.2, _radius * (0.76 + randf() * 0.08),
			0.88 + randf() * 0.2, mist_alpha, 0.16 + randf() * 0.14)
	n = _per_level(inner_mists)
	for i in n:
		_add_mist(_orbit_in, "mist", float(i) / n * TAU + 0.4, _radius * (0.42 + randf() * 0.14),
			0.72, inner_mist_alpha, 0.22 + randf() * 0.14)
	n = _per_level(columns)
	for i in n:
		_cols.append(_add_mist(_orbit_out, "column", float(i) / n * TAU + 0.13 + randf() * 0.15,
			_radius * (0.86 + randf() * 0.06), 0.95 + randf() * 0.15, column_alpha, 0.22 + randf() * 0.16))

## kind "mist": ô 72×40, chân ở hàng 36 (đẩy lên 16 px). "column": ô 64×112, chân ở hàng 108 (52 px).
func _add_mist(parent: Node3D, kind: String, angle: float, r: float, sc: float, alpha: float,
		delay: float) -> AnimatedSprite3D:
	var v := "a" if randf() < 0.5 else "b"
	var lift := 16.0 if kind == "mist" else 52.0
	var s := Vfx.make_sprite(spore_frames, StringName("%s_in_%s" % [kind, v]),
		billboard_pixel_size * sc, Vector2(0, lift))
	s.alpha_cut = SpriteBase3D.ALPHA_CUT_DISABLED    # cho phép mờ theo modulate.a
	s.modulate.a = alpha
	s.set_meta(&"kind", kind)
	s.set_meta(&"v", v)
	s.set_meta(&"alpha", alpha)
	s.visible = false
	parent.add_child(s)
	s.position = Vector3(cos(angle) * r, 0.0, sin(angle) * r)
	s.animation_finished.connect(_on_mist_done.bind(s))
	_mists.append(s)
	get_tree().create_timer(delay, false, true).timeout.connect(_start_mist.bind(s))
	return s

func _start_mist(s: AnimatedSprite3D) -> void:
	if not is_instance_valid(s) or not _active:
		return
	s.visible = true
	s.play(s.animation)

func _on_mist_done(s: AnimatedSprite3D) -> void:
	var a := String(s.animation)
	if a.contains("_out_"):
		s.visible = false
	elif a.contains("_in_"):
		s.play(StringName("%s_%s" % [s.get_meta(&"kind"), s.get_meta(&"v")]))

## Xoay 2 vòng sương; cột ở cung phía camera mờ dần rồi ẩn để không che người chơi.
func _update_orbits(delta: float) -> void:
	if _orbit_out == null:
		return
	_orbit_out.rotate_y(spin_speed * delta)
	_orbit_in.rotate_y(-spin_speed * 1.3 * delta)
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var toward := cam.global_basis.z               # từ cảnh hướng về camera
	toward.y = 0.0
	if toward.length() < 0.01:
		return
	toward = toward.normalized()
	for c in _cols:
		var d := c.global_position - global_position
		d.y = 0.0
		var front := d.normalized().dot(toward) if d.length() > 0.01 else 0.0
		var f := clampf(1.0 - (front + 0.05) / 0.4, 0.0, 1.0)
		c.modulate.a = float(c.get_meta(&"alpha")) * f

# =================== Hạt bào tử ===================

func _spawn_motes() -> void:
	if spore_frames == null or not spore_frames.has_animation(&"spore_mote"):
		return
	var mat := MaterialBank.shared([&"spore_mote", spore_frames], func() -> StandardMaterial3D:
		var m := StandardMaterial3D.new()
		m.albedo_texture = spore_frames.get_frame_texture(&"spore_mote", 1)
		m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		return m)
	var mesh := QuadMesh.new()
	mesh.size = Vector2.ONE * 8.0 * billboard_pixel_size
	mesh.material = mat
	var curve := Curve.new()
	curve.add_point(Vector2(0.0, 0.4))
	curve.add_point(Vector2(0.2, 1.0))
	curve.add_point(Vector2(1.0, 0.0))
	var p := CPUParticles3D.new()
	p.mesh = mesh
	p.amount = maxi(int(mote_amount * _radius * _radius / 6.25), 8)
	p.lifetime = mote_lifetime
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING
	p.emission_ring_axis = Vector3.UP
	p.emission_ring_radius = _radius * 0.92
	p.emission_ring_inner_radius = 0.2
	p.emission_ring_height = 0.4
	p.direction = Vector3.UP
	p.spread = 25.0
	p.gravity = Vector3(0.0, 0.15, 0.0)
	p.initial_velocity_min = 0.9
	p.initial_velocity_max = 1.8
	p.damping_min = 0.2
	p.damping_max = 0.5
	p.scale_amount_min = 0.8
	p.scale_amount_max = 1.4
	p.scale_amount_curve = curve
	add_child(p)
	p.position = Vector3.UP * 0.2
	p.emitting = true
	_motes = p

# =================== Tiện ích ===================

## Hiệu ứng chạy một lần, gắn vào thế giới (còn lại sau khi vùng bị xóa).
func _spawn_once(anim: StringName, pos: Vector3, lift_px: float, sc: float) -> void:
	if spore_frames == null:
		return
	var parent: Node = get_parent() if get_parent() else self
	Vfx.spawn_once(parent, spore_frames, anim, pos, billboard_pixel_size * sc, Vector2(0, lift_px))

func _per_level(arr: PackedInt32Array) -> int:
	return arr[clampi(level - 1, 0, arr.size() - 1)] if arr.size() > 0 else 0

func _flat_dist(p: Vector3) -> float:
	return Vector2(p.x - global_position.x, p.z - global_position.z).length()

func _now() -> float:
	return Time.get_ticks_msec() / 1000.0
