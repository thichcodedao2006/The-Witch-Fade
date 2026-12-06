# res://scenes/skills/player/moc/instances/forest_field.gd
class_name ForestField
extends SkillEntity

## Vùng rừng MOC-09 quanh chân người chơi. ForestBurstSkill sinh ra lúc hai tay áp đất (nghi thức).
##  1. begin():   vết nứt lan từ chân ra (decal crack_grow, chọn khung theo tầm nứt), rễ quắn trồi
##                lên dọc các khe chính khi vết nứt lan tới.
##  2. set_charge(): mỗi mức gồng: vết nứt lan tới bán kính mới, vòng rễ cũ chìm, vòng mới mọc.
##  3. burst():   nền rừng mở, sóng bùng, rừng nhiều lớp trồi từ tâm ra (chừa vòng trống quanh chân
##                và một lối nhìn hẹp phía camera), gai bật khắp vùng. Quái trong vùng: sát thương +
##                Choáng + Độc; quái thường văng ra ngoài mép (không có chỗ đứng → Dead); boss /
##                mini-boss chỉ choáng. Tường cây chặn quái cả hai phía và đạn của quái.
##                Cây đứng trước người chơi mà che người chơi thì mờ đi.
##  4. fade():    sau zone_time: cây héo, nền rừng tan, tự xóa sau fade_time.
## Số liệu: ForestBurstSkillData. Hình: MOC-09_forest / fx / ground_frames.tres (xem README MOC-09).

signal faded

@export var forest_frames: SpriteFrames
@export var fx_frames: SpriteFrames
@export var ground_frames: SpriteFrames

@export_group("Kích thước ảnh")
@export var billboard_pixel_size := 0.025
## Decal vẽ cho bán kính ground_drawn_radius ở pixel_size này.
@export var ground_pixel_size := 0.03125
@export var ground_drawn_radius := 5.0
@export var ground_height := 0.03

@export_group("Vết nứt, rễ quắn")
## Điểm dọc các khe nứt chính, cách nhau ~1 m, cho bán kính ground_drawn_radius (m, x / z).
@export var crack_points := PackedVector2Array()
## Tốc độ vết nứt lan (m/s).
@export var crack_speed := 7.0
## Rễ ở gần chân hơn chừng này thì không mọc.
@export var crack_vine_min := 1.0
## Khoảng cách rễ trên vòng giới hạn (m).
@export var rim_vine_spacing := 1.15

@export_group("Rừng")
@export var outer_spacing := 1.5
@export var edge_spacing := 0.8
@export var inner_ring_spacing := 0.95
## Cây / m² lấp bên trong.
@export var inner_density := 0.5
## Vòng trống quanh chân người chơi (m).
@export var clear_radius := 1.6
## Nửa bề rộng lối nhìn phía camera (m).
@export var gap_half := 0.9
## Cây mọc từ tâm ra mép trong chừng này giây.
@export var grow_time := 0.28
## Số cụm gai bật khắp vùng cho mỗi mét bán kính.
@export var thorns_per_meter := 4.0
@export var front_alpha := 0.4

@export_group("Tường cây")
## Quái bị giữ cách tường chừng này (m) ở phía nó đang đứng.
@export var wall_pad := 0.45
## Đạn của quái đi vào dải [r − 0,7, r + 0,4] thì bị chặn.
@export var wall_height := 5.0
@export var fade_time := 1.2

const BIG := [&"oak", &"oak2"]
const SMALL := [&"oak_young", &"oak_young2"]
const LOW := [&"bramble", &"bramble2"]
const VINES := [&"vine_a", &"vine_b", &"vine_c"]
## offset (px) cho gốc sprite trùng node (ô / gốc trong MOC-09_vfx.json).
const OFFSET := {
	&"oak": Vector2(0, 100), &"oak2": Vector2(0, 104), &"oak_young": Vector2(0, 78),
	&"oak_young2": Vector2(0, 78), &"bramble": Vector2(0, 28), &"bramble2": Vector2(0, 28),
	&"vine_a": Vector2(0, 34), &"vine_b": Vector2(0, 34), &"vine_c": Vector2(0, 34),
	&"thorn_hit": Vector2(0, 37), &"dust": Vector2(0, 10), &"poof": Vector2(0, 16), &"hit": Vector2.ZERO,
}
## Cỡ hiển thị gần đúng (m: rộng, cao) để biết cây có che người chơi không.
const SIZE := {
	&"oak": Vector2(5.8, 5.2), &"oak2": Vector2(5.4, 5.4), &"oak_young": Vector2(4.2, 4.0),
	&"oak_young2": Vector2(4.2, 3.8),
}

var _d: ForestBurstSkillData
var _max_r := 5.0
var _r := 3.0
var _reach := 0.0
var _target_reach := 3.0
var _crack: AnimatedSprite3D
var _zone: AnimatedSprite3D
var _vines: Array[Dictionary] = []          # {s, kind, tag}
var _trees: Array[Dictionary] = []          # {s, kind, tall}
var _burst := false
var _fading := false
var _sides: Dictionary = {}                 # instance_id quái → true: ở trong vùng

func _ready() -> void:
	_d = data as ForestBurstSkillData
	_max_r = _d.get_max_radius(level) if _d else 5.0
	_target_reach = _d.get_radius(level, 1) if _d else 3.0

# =================== API cho ForestBurstSkill ===================

## Hai tay áp đất: bắt đầu nứt.
func begin() -> void:
	if ground_frames == null:
		return
	_crack = Vfx.make_sprite(ground_frames, &"crack_grow", _ground_px(_max_r), Vector2.ZERO, false)
	_crack.axis = Vector3.AXIS_Y
	_crack.alpha_cut = SpriteBase3D.ALPHA_CUT_DISABLED
	_crack.render_priority = 1
	add_child(_crack)
	_crack.position = Vector3.UP * (ground_height + 0.01)
	_crack.stop()
	_crack.frame = 0

## Lên mức gồng: vết nứt lan tới bán kính mới, vòng rễ cũ chìm, vòng mới mọc.
func set_charge(charge: int) -> void:
	if _burst or _d == null:
		return
	_r = _d.get_radius(level, charge)
	_target_reach = _r
	_wither_vines(&"rim")
	var n := maxi(8, roundi(TAU * _r / rim_vine_spacing))
	for i in n:
		var a := float(i) / n * TAU + randf() * 0.1
		_add_vine(Vector3(cos(a) * _r, 0.0, sin(a) * _r), &"rim", randf() * 0.15)

## Rừng bùng ở mức gồng charge. Trả về số quái trúng đòn.
func burst(charge: int) -> int:
	if _burst or _d == null:
		return 0
	_burst = true
	_r = _d.get_radius(level, charge)
	_close_cracks()
	_wither_vines(&"rim")
	for v in _vines:
		var vs := _sprite(v)
		if vs and Vector2(vs.position.x, vs.position.z).length() < clear_radius:
			_wither_one(v)
	_spawn_zone()
	_spawn_wave()
	_plant_forest()
	_spawn_thorns()
	var hits := _strike(charge)
	get_tree().create_timer(_d.get_zone_time(level), false).timeout.connect(fade)
	return hits

## Người chơi chết / skill bị hủy trước khi bùng: rễ chìm, vết nứt tắt, xóa.
func abort() -> void:
	_burst = true
	_close_cracks()
	fade()

func fade() -> void:
	if _fading:
		return
	_fading = true
	if _zone:
		_zone.play(&"zone_fade")
	for t in _trees:
		get_tree().create_timer(randf() * 0.35, false).timeout.connect(_wither_tree.bind(t))
	for v in _vines:
		_wither_one(v)
	await wait(fade_time)
	faded.emit()
	queue_free()

func get_radius() -> float:
	return _r

# =================== Mỗi frame ===================

func _physics_process(delta: float) -> void:
	if not _burst:
		_grow_cracks(delta)
		return
	if _fading:
		return
	_hold_wall()
	_block_projectiles()
	_fade_front_trees()

func _grow_cracks(delta: float) -> void:
	if _crack == null:
		return
	var before := _reach
	_reach = minf(_target_reach, _reach + crack_speed * delta)
	var full := _max_r * 1.05                   # decal phóng theo _max_r: khe dài nhất ≈ 1,05 × bán kính
	_crack.frame = clampi(roundi(_reach / full * 12.0) - 1, 0, 11)
	_crack.modulate.a = 0.85 + 0.15 * sin(Time.get_ticks_msec() * 0.014)
	# rễ quắn dọc khe nứt
	var k := _max_r / ground_drawn_radius
	for p in crack_points:
		var pos := Vector3(p.x * k, 0.0, p.y * k)
		var d := Vector2(pos.x, pos.z).length()
		if d > before and d <= _reach and d >= crack_vine_min:
			_add_vine(pos, &"crack", 0.0)

func _close_cracks() -> void:
	if _crack == null:
		return
	var c := _crack
	_crack = null
	var tw := c.create_tween()
	tw.tween_property(c, "modulate:a", 0.0, 0.35)
	tw.tween_callback(c.queue_free)

# =================== Rễ quắn ===================

func _add_vine(local_pos: Vector3, tag: StringName, delay: float) -> void:
	if forest_frames == null:
		return
	var pos: Variant = _ground_at(local_pos)
	if pos == null:
		return
	var kind: StringName = VINES[randi() % VINES.size()]
	var sc := 0.8 + randf() * 0.4
	var s := Vfx.make_sprite(forest_frames, StringName(String(kind) + "_grow"), billboard_pixel_size * sc, OFFSET[kind])
	s.flip_h = randf() < 0.5
	s.visible = false
	add_child(s)
	s.global_position = pos
	var v := {s = s, kind = kind, tag = tag, dead = false}
	s.animation_finished.connect(_on_vine_done.bind(v))
	_vines.append(v)
	_start_sprite(s, StringName(String(kind) + "_grow"), delay)

func _on_vine_done(v: Dictionary) -> void:
	var s := _sprite(v)
	if s == null:
		return
	if String(s.animation).ends_with("_grow"):
		s.play(StringName(String(v.kind) + "_idle"))
	elif String(s.animation).ends_with("_wither"):
		_vines.erase(v)
		s.queue_free()

func _wither_one(v: Dictionary) -> void:
	if v.dead:
		return
	v.dead = true
	var s := _sprite(v)
	if s == null:
		return
	if not s.visible:
		s.queue_free()
		return
	s.play(StringName(String(v.kind) + "_wither"))

func _wither_vines(tag: StringName) -> void:
	for v in _vines:
		if v.tag == tag:
			_wither_one(v)

# =================== Rừng ===================

func _plant_forest() -> void:
	_ring(_r + 0.5, outer_spacing, 0.3, BIG, 1.0)        # đại thụ lớp ngoài
	_ring(_r - 0.1, edge_spacing, 0.15, BIG + SMALL, 0.95)  # lớp mép: đại thụ xen cây non
	_ring(_r - 0.9, inner_ring_spacing, 0.3, SMALL, 0.9)
	var inner_r := _r - 1.3
	if inner_r > clear_radius:
		var n := roundi(PI * (inner_r * inner_r - clear_radius * clear_radius) * inner_density)
		for i in n:
			var a := randf() * TAU
			var rr := sqrt(clear_radius * clear_radius + randf() * (inner_r * inner_r - clear_radius * clear_radius))
			_plant(Vector3(cos(a) * rr, 0.0, sin(a) * rr), SMALL, 0.75)

func _ring(rr: float, spacing: float, jitter: float, kinds: Array, sc: float) -> void:
	var n := maxi(6, roundi(TAU * rr / spacing))
	for i in n:
		var a := float(i) / n * TAU + (randf() - 0.5) * jitter
		var q := rr + (randf() - 0.5) * 0.3
		_plant(Vector3(cos(a) * q, 0.0, sin(a) * q), kinds, sc)

## Trong lối nhìn phía camera chỉ mọc bụi gai thấp / rễ.
func _plant(local_pos: Vector3, kinds: Array, sc: float) -> void:
	if forest_frames == null:
		return
	var pos: Variant = _ground_at(local_pos)
	if pos == null:
		return
	var toward := _toward_camera()
	var along := local_pos.dot(toward)
	var side := Vector3.UP.cross(toward).normalized()
	var lat := absf(local_pos.dot(side))
	var lane := along > 0.0 and lat < gap_half + (0.25 if along > _r - 1.2 else 0.0)
	var kind: StringName
	if lane:
		if randf() > 0.85:
			_add_vine(local_pos, &"forest", _grow_delay(local_pos))
			return
		kind = LOW[randi() % LOW.size()]
	else:
		kind = kinds[randi() % kinds.size()]
	var scale_k := sc * (0.9 + randf() * 0.2)
	var s := Vfx.make_sprite(forest_frames, StringName(String(kind) + "_rise"), billboard_pixel_size * scale_k, OFFSET[kind])
	s.flip_h = randf() < 0.5
	s.visible = false
	add_child(s)
	s.global_position = pos
	var t := {s = s, kind = kind, tall = SIZE.has(kind), sc = scale_k, dead = false}
	s.animation_finished.connect(_on_tree_done.bind(t))
	_trees.append(t)
	_start_sprite(s, StringName(String(kind) + "_rise"), _grow_delay(local_pos))

func _grow_delay(local_pos: Vector3) -> float:
	return 0.03 + Vector2(local_pos.x, local_pos.z).length() / maxf(_r, 0.1) * grow_time + randf() * 0.06

func _on_tree_done(t: Dictionary) -> void:
	var s := _sprite(t)
	if s == null:
		return
	if String(s.animation).ends_with("_rise"):
		s.play(StringName(String(t.kind) + "_idle"))
		s.frame = randi() % 4
	elif String(s.animation).ends_with("_wither"):
		s.visible = false

func _wither_tree(t: Dictionary) -> void:
	var s := _sprite(t)
	if t.dead or s == null:
		return
	t.dead = true
	if s.visible:
		s.modulate.a = 1.0
		s.play(StringName(String(t.kind) + "_wither"))

## Cây cao đứng giữa người chơi và camera mà che người chơi thì mờ đi.
func _fade_front_trees() -> void:
	if not is_instance_valid(caster):
		return
	var toward := _toward_camera()
	var side := Vector3.UP.cross(toward).normalized()
	var p := caster.global_position
	for t in _trees:
		if not t.tall or t.dead:
			continue
		var s := _sprite(t)
		if s == null or not s.visible:
			continue
		var d := s.global_position - p
		d.y = 0.0
		var along := d.dot(toward)
		var size: Vector2 = SIZE[t.kind] * float(t.sc)
		# camera nghiêng 45°: tán cao h che được tới khoảng h phía sau gốc cây
		var hide := along > 0.0 and along < size.y and absf(d.dot(side)) < size.x * 0.5 + 0.4
		var a := front_alpha if hide else 1.0
		if not is_equal_approx(s.modulate.a, a):
			s.alpha_cut = SpriteBase3D.ALPHA_CUT_DISABLED if hide else SpriteBase3D.ALPHA_CUT_DISCARD
			s.modulate.a = a

# =================== Đòn, văng ===================

func _strike(charge: int) -> int:
	var b := AreaBlast.new()
	b.source = caster
	b.skill_id = data.id
	b.element = data.element
	b.power = _d.get_charge_power(level, charge)
	b.radius = _r + 0.2
	b.secondary_ratio = 1.0                      # tối thượng: mọi quái trong vùng nhận đủ
	b.mask = caster.target_hurt_mask
	b.statuses = _d.get_burst_statuses(level)
	b.can_trigger_reaction = true
	var center := global_position + Vector3.UP * 1.0
	var targets := b.find_targets(caster, center)
	b.detonate(caster, center)
	for hurt in targets:
		if not is_instance_valid(hurt):
			continue
		var enemy := hurt.owner as EnemyCharacter
		var feet := hurt.global_position
		if enemy:
			feet = enemy.global_position
		_spawn_once(&"thorn_hit", Vector3(feet.x, global_position.y, feet.z), 1.0)
		_spawn_once(&"hit", hurt.global_position, 1.0)
		if enemy == null or (enemy.health and enemy.health.is_dead):
			continue
		var st := enemy.status
		if st and (st.is_boss or st.is_miniboss):
			_sides[enemy.get_instance_id()] = true   # boss không văng: ở lại trong vùng
			continue
		_launch(enemy)
	return targets.size()

func _launch(enemy: EnemyCharacter) -> void:
	var dir := enemy.global_position - global_position
	dir.y = 0.0
	if dir.length() < 0.05:
		dir = Vector3(randf() - 0.5, 0.0, randf() - 0.5)
	dir = dir.normalized()
	var dist := _r + randf_range(_d.launch_margin.x, _d.launch_margin.y)
	var dest := global_position + dir * dist
	var flying := enemy.is_flying()
	var land: Variant = _landing(dest, enemy, flying)
	var to: Vector3 = land if land != null else dest
	if flying:
		to.y = enemy.global_position.y
	_sides[enemy.get_instance_id()] = false
	await enemy.launch_to(to, _d.launch_time, _d.launch_height)
	if not is_instance_valid(enemy) or (enemy.health and enemy.health.is_dead):
		return
	if land == null:
		_spawn_once(&"poof", enemy.global_position, 1.0)
		enemy.kill(caster)                       # không có chỗ đứng: vào state Dead
	else:
		_spawn_once(&"dust", enemy.global_position, 1.0)

## Điểm rơi hợp lệ, hoặc null nếu không có chỗ đứng (vực, trong vách, đỉnh vách cao).
func _landing(dest: Vector3, enemy: Node3D, flying: bool) -> Variant:
	var base_y := enemy.global_position.y
	var hit: Variant = Ground.ray(self, Vector3(dest.x, base_y + 2.5, dest.z), Vector3(dest.x, base_y - 8.0, dest.z))
	if hit == null and not flying:
		return null
	var p: Vector3 = hit if hit != null else dest
	if not flying and p.y > base_y + _d.max_step_up:
		return null
	var shape := SphereShape3D.new()
	shape.radius = 0.35
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = shape
	q.transform = Transform3D(Basis.IDENTITY, p + Vector3.UP * 0.7)
	q.collision_mask = Ground.WORLD_MASK
	q.collide_with_bodies = true
	q.collide_with_areas = false
	if not get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty():
		return null
	return p

# =================== Tường cây ===================

## Quái ngoài không vào được, quái trong (boss) không ra được. Quái mới tới xét lần đầu thấy.
func _hold_wall() -> void:
	var c := global_position
	for n in get_tree().get_nodes_in_group(Constants.Groups.ENEMY):
		var e := n as EnemyCharacter
		if e == null or (e.health and e.health.is_dead) or e.is_launching():
			continue
		var d := Vector2(e.global_position.x - c.x, e.global_position.z - c.z)
		var dist := d.length()
		if dist > _r + 3.0:
			continue
		var key := e.get_instance_id()
		if not _sides.has(key):
			_sides[key] = dist < _r
		var inside: bool = _sides[key]
		var lim := _r - wall_pad if inside else _r + wall_pad
		if (inside and dist > lim) or (not inside and dist < lim):
			var u := d / maxf(dist, 0.001)
			e.global_position.x = c.x + u.x * lim
			e.global_position.z = c.z + u.y * lim
			var v := Vector2(e.velocity.x, e.velocity.z)
			var radial := v.dot(u)
			if (inside and radial > 0.0) or (not inside and radial < 0.0):
				v -= u * radial
				e.velocity.x = v.x
				e.velocity.z = v.y

func _block_projectiles() -> void:
	for n in get_tree().get_nodes_in_group(Projectile3D.GROUP):
		var p := n as Projectile3D
		if p == null or not is_instance_valid(p):
			continue
		var src := p.get_source()
		if src == null or src == caster or not src.is_in_group(Constants.Groups.ENEMY):
			continue
		var h := p.global_position.y - global_position.y
		var dist := Vector2(p.global_position.x - global_position.x, p.global_position.z - global_position.z).length()
		if h < -0.5 or h > wall_height or dist < _r - 0.7 or dist > _r + 0.4:
			continue
		_spawn_once(&"hit", p.global_position, 0.6)
		p.block()

# =================== Hình phụ ===================

func _spawn_zone() -> void:
	if ground_frames == null:
		return
	_zone = Vfx.make_sprite(ground_frames, &"zone_open", _ground_px(_r), Vector2.ZERO, false)
	_zone.axis = Vector3.AXIS_Y
	add_child(_zone)
	_zone.position = Vector3.UP * ground_height
	_zone.animation_finished.connect(func() -> void:
		if is_instance_valid(_zone) and _zone.animation == &"zone_open" and not _fading:
			_zone.play(&"zone"))
	_zone.play(&"zone_open")

func _spawn_wave() -> void:
	if ground_frames == null:
		return
	var s := Vfx.spawn_once(self, ground_frames, &"burst_wave", global_position + Vector3.UP * (ground_height + 0.02),
		_ground_px(_r), Vector2.ZERO, false)
	s.axis = Vector3.AXIS_Y

func _spawn_thorns() -> void:
	var n := roundi(_r * thorns_per_meter)
	for i in n:
		var a := randf() * TAU
		var rr := 1.0 + randf() * maxf(_r - 1.2, 0.1)
		var local := Vector3(cos(a) * rr, 0.0, sin(a) * rr)
		var pos: Variant = _ground_at(local)
		if pos == null:
			continue
		var delay := rr / _r * 0.2
		get_tree().create_timer(delay, false).timeout.connect(_spawn_once.bind(&"thorn_hit", pos, 1.0))

func _spawn_once(anim: StringName, pos: Vector3, sc: float) -> void:
	var frames := forest_frames if forest_frames and forest_frames.has_animation(anim) else fx_frames
	if frames == null or not frames.has_animation(anim) or not is_inside_tree():
		return
	var parent: Node = get_parent() if get_parent() else self
	Vfx.spawn_once(parent, frames, anim, pos, billboard_pixel_size * sc, OFFSET.get(anim, Vector2.ZERO))

func _start_sprite(s: AnimatedSprite3D, anim: StringName, delay: float) -> void:
	if delay <= 0.0:
		s.visible = true
		s.play(anim)
		return
	get_tree().create_timer(delay, false).timeout.connect(func() -> void:
		if is_instance_valid(s) and not _fading:
			s.visible = true
			s.play(anim))

# =================== Tiện ích ===================

## Sprite của một cây / rễ trong danh sách, hoặc null nếu đã bị xóa (rễ héo xong tự xóa).
func _sprite(e: Dictionary) -> AnimatedSprite3D:
	if not is_instance_valid(e.s):
		return null
	return e.s as AnimatedSprite3D

## Điểm mặt đất dưới vị trí (toạ độ so với tâm vùng), hoặc null (vực, đỉnh vách cao hơn chân).
func _ground_at(local_pos: Vector3) -> Variant:
	var p := global_position + local_pos
	var hit: Variant = Ground.ray(self, p + Vector3.UP * 2.5, p + Vector3.DOWN * 6.0)
	if hit == null:
		return null
	var h: Vector3 = hit
	if h.y > global_position.y + 0.8:
		return null
	return h

func _ground_px(r: float) -> float:
	return ground_pixel_size * r / ground_drawn_radius

## Hướng ngang từ cảnh về phía camera.
func _toward_camera() -> Vector3:
	var cam := get_viewport().get_camera_3d()
	var t := cam.global_basis.z if cam else Vector3.BACK
	t.y = 0.0
	return t.normalized() if t.length() > 0.01 else Vector3.BACK
