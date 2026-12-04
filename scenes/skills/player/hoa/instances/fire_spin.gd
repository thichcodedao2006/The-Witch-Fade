class_name FireSpin
extends SkillEntity

## Lốc lửa HOA-03 tại điểm nhắm. Số liệu đọc từ FireSpinSkillData theo cấp.
## Hình: vòng đất nằm phẳng (ground, Billboard tắt) + cột lửa billboard do code rải quanh mép.
## telegraph (tùy chọn) → rise → loop (gây đòn suốt rise + loop) → fade + Bùng nổ → tự xóa.
## collapse(true): nhấn lại skill → lốc siết lại rồi nổ sớm.

signal finished

enum Side { OUT, WALL, IN }

## Vòng đất: AnimatedSprite3D nằm phẳng (Axis Y, Billboard tắt), frames HOA-03_ground_frames.
@export var ground: AnimatedSprite3D
## Bán kính dải lửa trong hình vòng đất ở scale 1 (m). Sheet hiện tại: 80 px × 0.03125 = 2,5 m.
@export var ground_art_radius := 2.5
## Giây chạy anim telegraph trước khi lốc dựng (không gây đòn). 0 = dựng ngay.
@export var telegraph_time := 0.0
## Độ cao tâm vùng dò mục tiêu so với mặt đất (m).
@export var probe_height := 0.5

@export_group("Cột lửa")
@export var pillar_frames: SpriteFrames
@export var pillar_pixel_size := 0.03125
## Chân cột trong khung 40×72 ở y = 68 → dịch hình lên 32 px.
@export var pillar_offset := Vector2(0, 32)
## Khoảng cách giữa hai cột trên vòng (m).
@export var pillar_spacing := 1.0
## Thời gian để cột mọc lần lượt hết một vòng (giây).
@export var rise_sweep := 0.3
## Cột tắt lệch nhau ngẫu nhiên trong khoảng này (giây).
@export var fade_spread := 0.2
## Tốc độ xoay của vòng cột quanh tâm (độ/giây). 0 = đứng yên.
@export var spin_speed := 40.0

@export_group("Siết lốc (nhấn lại)")
## Tỉ lệ thu bán kính khi siết sớm. 1 = không thu.
@export var squeeze_scale := 0.6
@export var squeeze_time := 0.15

@export_group("Băng qua")
## Frames chứa anim cross_hit (sheet cũ HOA-03_frames.tres).
@export var cross_frames: SpriteFrames
@export var cross_anim: StringName = &"cross_hit"
@export var cross_pixel_size := 0.03125

@export_group("Animation")
@export var telegraph_anim: StringName = &"telegraph"
@export var rise_anim: StringName = &"rise"
@export var loop_anim: StringName = &"loop"
@export var fade_anim: StringName = &"fade"

var _d: FireSpinSkillData
var _radius := 2.5
var _squeeze := 1.0               # hệ số bán kính hiện tại (siết sớm → squeeze_scale)
var _half_wall := 0.25
var _time_left := 3.0
var _tick_left := 0.0
var _mask := 0
var _active := false
var _ending := false
var _first_scan := true
var _side := {}                   # owner -> Side ở lần dò trước
var _cross_cd := {}               # owner -> giây còn lại
var _pillar_root: Node3D
var _pillars: Array[AnimatedSprite3D] = []
var _pillar_dirs: Array[Vector3] = []

func _ready() -> void:
	_d = data as FireSpinSkillData
	if _d == null:
		push_warning("FireSpin: cần FireSpinSkillData")
		queue_free()
		return
	_radius = _d.get_radius(level)
	_half_wall = _d.wall_thickness * 0.5
	_time_left = _d.get_duration(level)
	_mask = caster.target_hurt_mask
	if ground:
		ground.animation_finished.connect(_on_ground_finished)
	_build_pillars()
	_apply_radius()
	_start()

func _start() -> void:
	if telegraph_time > 0.0 and _has(ground, telegraph_anim):
		_play(ground, telegraph_anim)
		await wait(telegraph_time)
		if not is_inside_tree() or _ending:
			return
	_play(ground, rise_anim)
	_active = true
	_rise_pillars()

func is_ending() -> bool:
	return _ending

func _process(delta: float) -> void:
	if _pillar_root and spin_speed != 0.0:
		_pillar_root.rotate_y(deg_to_rad(spin_speed) * delta)

func _physics_process(delta: float) -> void:
	for k in _cross_cd.keys():
		_cross_cd[k] -= delta
		if _cross_cd[k] <= 0.0:
			_cross_cd.erase(k)
	if not _active or _ending:
		return
	_time_left -= delta
	var sides := _scan()
	_tick_left -= delta
	if _tick_left <= 0.0:
		_tick_left += _d.inside_interval
		_burn_inside(sides)
	if _time_left <= 0.0:
		collapse(false)

## Kết thúc lốc: (siết) → Bùng nổ → fade → tự xóa.
func collapse(early := true) -> void:
	if _ending:
		return
	_ending = true
	_active = false
	finished.emit()
	if early and squeeze_scale < 1.0:
		var tw := create_tween()
		tw.tween_method(_set_squeeze, 1.0, squeeze_scale, squeeze_time) \
			.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
		await tw.finished
		if not is_inside_tree():
			return
	var src: Node = caster if is_instance_valid(caster) else null
	BurnBurst.detonate_area(self, global_position + Vector3.UP * probe_height,
		_radius * _squeeze + _half_wall, src, _mask, data.id, _d.burst_mult)
	_play(ground, fade_anim)
	_fade_pillars()
	await wait(_fade_total())
	if is_inside_tree():
		queue_free()

# ---------- Dò mục tiêu ----------

## Phân loại mục tiêu quanh lốc, gây đòn băng qua. Trả về {HurtArea3D: Side}.
func _scan() -> Dictionary:
	var finder := AreaBlast.new()                  # chỉ mượn find_targets
	finder.source = caster if is_instance_valid(caster) else null
	finder.radius = _radius + _half_wall + 0.5     # dư ra để thấy quái trước khi chạm tường
	finder.mask = _mask
	var now := {}
	var new_side := {}
	for hurt in finder.find_targets(self, global_position + Vector3.UP * probe_height):
		if new_side.has(hurt.owner):               # 1 quái nhiều HurtArea
			continue
		var side := _side_of(hurt.global_position)
		var prev: int = Side.OUT
		if _side.has(hurt.owner):
			prev = _side[hurt.owner]
		elif _first_scan and side == Side.IN:
			prev = Side.IN                         # đứng sẵn trong lốc: bị nhốt, không tính băng qua
		if side != prev and (side == Side.WALL or prev != Side.WALL):
			_cross_hit(hurt)
		new_side[hurt.owner] = side
		now[hurt] = side
	_side = new_side
	_first_scan = false
	return now

func _side_of(pos: Vector3) -> int:
	var d := Vector2(pos.x - global_position.x, pos.z - global_position.z).length()
	if d > _radius + _half_wall:
		return Side.OUT
	if d >= _radius - _half_wall:
		return Side.WALL
	return Side.IN

func _cross_hit(hurt: HurtArea3D) -> void:
	if _cross_cd.has(hurt.owner):
		return
	_cross_cd[hurt.owner] = _d.cross_cooldown
	var p := DamagePacket.new()
	p.source = caster if is_instance_valid(caster) else null
	p.skill_id = data.id
	p.element = data.element
	p.power = data.get_power(level)
	p.apply_statuses = _burn_list(_d.cross_burn_stacks)
	p.hit_position = hurt.global_position
	hurt.receive_hit(p)
	if cross_frames and cross_frames.has_animation(cross_anim):
		Vfx.spawn_once(get_parent(), cross_frames, cross_anim, hurt.global_position, cross_pixel_size)

func _burn_inside(sides: Dictionary) -> void:
	if _d.burn_status == null or _d.inside_burn_stacks <= 0:
		return
	var src: Node = caster if is_instance_valid(caster) else null
	for hurt: HurtArea3D in sides:
		if sides[hurt] == Side.OUT or hurt.status == null \
				or hurt.health == null or hurt.health.is_dead:
			continue
		for i in _d.inside_burn_stacks:
			if not hurt.status.resists(_d.burn_status.id):
				hurt.status.apply(_d.burn_status, src)

func _burn_list(stacks: int) -> Array[StatusData]:
	var out: Array[StatusData] = []
	if _d.burn_status:
		for i in stacks:
			out.append(_d.burn_status)
	return out

# ---------- Cột lửa ----------

func _build_pillars() -> void:
	if pillar_frames == null:
		return
	_pillar_root = Node3D.new()
	_pillar_root.name = "Pillars"
	add_child(_pillar_root)
	var count := maxi(6, roundi(TAU * _radius / pillar_spacing))
	var offset := randf() * TAU
	for i in count:
		var a := offset + TAU * i / count
		var p := Vfx.make_sprite(pillar_frames, rise_anim, pillar_pixel_size, pillar_offset, true)
		p.flip_h = randf() < 0.5
		p.visible = false
		_pillar_root.add_child(p)
		_pillars.append(p)
		_pillar_dirs.append(Vector3(cos(a), 0.0, sin(a)))

## Đặt lại vòng đất + vị trí cột theo bán kính hiện tại (× hệ số siết).
func _apply_radius() -> void:
	var r := _radius * _squeeze
	if ground and ground_art_radius > 0.0:
		ground.scale = Vector3.ONE * (r / ground_art_radius)
	for i in _pillars.size():
		_pillars[i].position = _pillar_dirs[i] * r

func _set_squeeze(k: float) -> void:
	_squeeze = k
	_apply_radius()

func _rise_pillars() -> void:
	for i in _pillars.size():
		var p := _pillars[i]
		var delay := rise_sweep * i / maxf(_pillars.size(), 1)
		get_tree().create_timer(delay, false).timeout.connect(_rise_one.bind(p))

func _rise_one(p: AnimatedSprite3D) -> void:
	if not is_instance_valid(p) or _ending:
		return
	p.visible = true
	p.animation_finished.connect(_on_pillar_finished.bind(p))
	_play(p, rise_anim)

func _on_pillar_finished(p: AnimatedSprite3D) -> void:
	if p.animation == rise_anim and not _ending:
		_play(p, loop_anim)
		p.frame = randi() % maxi(p.sprite_frames.get_frame_count(loop_anim), 1)   # lệch nhịp
	elif p.animation == fade_anim:
		p.visible = false

func _fade_pillars() -> void:
	for p in _pillars:
		if not p.visible:
			continue
		get_tree().create_timer(randf() * fade_spread, false).timeout.connect(
			func(): if is_instance_valid(p): _play(p, fade_anim))

func _fade_total() -> float:
	var t := 0.1
	if ground and _has(ground, fade_anim):
		t = maxf(t, anim_length(ground, fade_anim))
	if not _pillars.is_empty() and _has(_pillars[0], fade_anim):
		t = maxf(t, fade_spread + anim_length(_pillars[0], fade_anim))
	return t

# ---------- Hình ảnh ----------

func _on_ground_finished() -> void:
	if ground.animation == rise_anim and not _ending:
		_play(ground, loop_anim)

func _has(s: AnimatedSprite3D, anim: StringName) -> bool:
	return s != null and s.sprite_frames != null and s.sprite_frames.has_animation(anim)

func _play(s: AnimatedSprite3D, anim: StringName) -> void:
	if _has(s, anim):
		s.play(anim)
