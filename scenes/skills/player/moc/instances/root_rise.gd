# res://scenes/skills/player/moc/instances/root_rise.gd
class_name RootRise
extends SkillEntity

## MOC-02 Rễ Trói, sinh tại điểm nhắm ngay lúc bấm:
##   1. Vòng tròn hiện quanh vùng, một đường xanh chạy hết vòng trong đúng delay của AreaSkillData.
##   2. Đường xanh chạy hết vòng: rễ nhọn đâm lên KÍN cả vùng, chống chéo lên nhau, lan từ tâm ra mép.
##      Mọi quái đang chạm vùng đúng lúc đó nhận đòn + Choáng, không chốt mục tiêu từ trước.
##      Mỗi con trúng đòn có thêm vài rễ dài đâm chéo qua người (pierce).
##   3. Rễ đứng yên hết control_duration rồi rút xuống đất từ mép vào tâm.
## Rễ chỉ gây đòn một lần lúc trồi; quái đi vào sau đó không bị gì và không bị chặn đường.
## Thời gian choáng = control_duration theo cấp; boss nhân boss_duration_mult của snare_status.

@export_group("Trạng thái")
## Khóa đi và đánh, mang tag root (Bùng nổ +10%) và entangle (Cháy đau hơn 15%).
@export var snare_status: StatusData
@export var hit_height := 1.8

@export_group("Rễ")
@export var spike_frames: SpriteFrames
## Hậu tố kiểu rễ trong spike_frames (rise_a, hold_a, wither_a…). Mọi kiểu vẽ ngả sang phải.
@export var long_variants: Array[StringName] = [&"a", &"b", &"c", &"f"]
@export var mid_variants: Array[StringName] = [&"d", &"b", &"c"]
@export var small_variants: Array[StringName] = [&"e"]
## Vật liệu có dịch độ sâu như sprite quái, để rễ phía trước che được chân quái.
@export var spike_material: Material
@export var spike_pixel_size := 0.03
## Toạ độ y (pixel) của gốc rễ trong ô sheet.
@export var spike_base_px := 86.0
## Khoảng cách giữa hai rễ dài liền nhau quanh mép (mét).
@export var edge_spacing := 1.25
@export var edge_scale := Vector2(0.75, 1.2)
## Số rễ bên trong trên mỗi m². Tăng thì dày hơn nhưng che quái nhiều hơn.
@export var inner_density := 0.95
@export var inner_min_gap := 0.75
@export_range(0.1, 1.0) var inner_extent := 0.86
@export var inner_scale := Vector2(0.6, 1.0)
## Tỉ lệ rễ nhỏ / rễ dài ở bên trong; còn lại là rễ vừa.
@export_range(0.0, 1.0) var small_ratio := 0.5
@export_range(0.0, 1.0) var long_ratio := 0.2
## Thời gian lan từ tâm ra mép khi trồi, và từ mép vào tâm khi rút.
@export var rise_spread := 0.1

@export_group("Rễ đâm xuyên quái trúng đòn")
@export var pierce_variants: Array[StringName] = [&"b", &"a", &"b"]
## Gốc rễ cách chân quái (mét). x: sang hai bên, y: về phía trước / sau.
@export var pierce_offset := Vector2(0.75, 0.3)
@export var pierce_scale := Vector2(0.85, 1.05)

@export_group("Cảm giác trúng đòn")
@export var hitstop_time := 0.08
@export var shake_strength := 0.14
@export var shake_time := 0.16

@export_group("Node trong scene")
@export var hit_area: HitArea3D
## Đất bắn lên lúc rễ trồi. Vùng phát tự khớp bán kính.
@export var burst: GPUParticles3D

## RootBindSkill gán trước khi thêm vào thế giới.
var clap_time := 0.1875                        # từ lúc bấm tới lúc hai tay chạm nhau
var feet_offset := Vector3.ZERO                # chân sprite so với gốc người chơi

var _status: StatusData
var _radius := 3.5
var _spikes: Array[Dictionary] = []            # {sprite, variant, delay}
var _soil: RootGroundMark
var _withering := false


func _ready() -> void:
	var d := data as AreaSkillData
	_radius = maxf(area_size().x, 0.5)
	var delay := maxf(d.get_delay(level) if d else 0.0, 0.0)
	var hold: float = d.get_control_duration(level) if d else 0.0
	if snare_status:
		_status = snare_status.duplicate()
		if hold > 0.0:
			_status.duration = hold
		hold = _status.duration
	setup_hit_area(hit_area, data.get_power(level))
	hit_area.ground_only = false                 # rễ trồi cao: quái bay thấp cũng dính
	_setup_burst()
	_build_spikes()
	_pulse_at_clap()

	var ring := _add_mark(global_position)
	ring.add_disc(_radius, 0.1, 1.0)
	ring.add_ring(_radius)
	ring.commit()
	ring.ahead = 0.45
	ring.grow = 0.0
	ring.create_tween().tween_property(ring, ^"grow", 1.0, maxf(delay, 0.01))

	await wait(delay)
	if not still_valid():
		return
	ring.fade_out(0.25)
	_erupt()

	await wait(hold)
	if not is_inside_tree():
		return
	await wait(_wither())
	queue_free()

# =================== Rễ trồi ===================

func _erupt() -> void:
	AudioManager.play_at(&"MOC-04_burst", global_position)   # dùng chung tiếng bùng gai
	var soil := _add_mark(global_position)
	soil.add_disc(_radius, 0.4)
	soil.commit()
	soil.create_tween().tween_property(soil, ^"fade", 1.0, 0.15).from(0.0)
	_soil = soil
	if burst:
		burst.restart()
	for s in _spikes:
		_rise_spike(s)

	var struck: Array[Node] = []                 # quái có nhiều vùng nhận đòn: chỉ ăn đòn một lần
	for a in _hurt_areas():
		var target := a.owner as Node3D
		if target == null or struck.has(target) or not hit_area.hit(a):
			continue
		struck.append(target)
		_stun(target)
		_pierce(target)
	if not struck.is_empty():
		shake_camera(shake_strength, shake_time)
		if hitstop_time > 0.0:
			ScreenFX.hitstop(hitstop_time)


func _stun(target: Node3D) -> void:
	var st := target.get(&"status") as StatusComponent
	var hp := target.get(&"health") as HealthComponent
	if _status == null or st == null or (hp and hp.is_dead) or st.resists(_status.id):
		return
	st.apply(_status, caster)


## Vùng nhận đòn đang chạm khối trụ của vùng rễ, tính ngay lúc gọi.
func _hurt_areas() -> Array[Area3D]:
	var cyl := CylinderShape3D.new()
	cyl.radius = _radius
	cyl.height = hit_height
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = cyl
	q.transform = Transform3D(Basis(), global_position + Vector3.UP * hit_height * 0.5)
	q.collision_mask = caster.target_hurt_mask
	q.collide_with_areas = true
	q.collide_with_bodies = false
	var out: Array[Area3D] = []
	for h in get_world_3d().direct_space_state.intersect_shape(q, 64):
		var a := h.collider as Area3D
		if a and a.owner != caster and not out.has(a):
			out.append(a)
	return out

# =================== Hình ảnh ===================

## Vòng xanh nở nhanh dưới chân người chơi lúc hai tay chạm nhau.
func _pulse_at_clap() -> void:
	await wait(clap_time)
	if not still_valid():
		return
	var m := _add_mark(Ground.snap(caster, caster.global_position + feet_offset, Ground.WORLD_MASK, 0.6, 3.0))
	m.add_ring(1.7, 48, 0.09)
	m.commit()
	m.scale = Vector3(0.2, 1.0, 0.2)
	m.create_tween().tween_property(m, ^"scale", Vector3.ONE, 0.3)
	m.fade_out(0.3)


func _add_mark(pos: Vector3) -> RootGroundMark:
	var m := RootGroundMark.new()
	add_child(m)
	m.global_position = pos
	return m


func _setup_burst() -> void:
	if burst == null or not burst.process_material is ParticleProcessMaterial:
		return
	var m := burst.process_material.duplicate() as ParticleProcessMaterial
	m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	m.emission_box_extents = Vector3(_radius * 0.7, 0.05, _radius * 0.7)
	burst.process_material = m


func _build_spikes() -> void:
	if spike_frames == null:
		return
	# Quanh mép: rễ dài ngả vào trong, thỉnh thoảng ngả ngược lại để bắt chéo nhau
	var n_edge := maxi(6, roundi(TAU * _radius / edge_spacing))
	for i in n_edge:
		var at := Vector2.from_angle(TAU * (i + randf_range(-0.2, 0.2)) / n_edge) * _radius * randf_range(0.88, 0.98)
		var inward := at.x > 0.0
		_add_spike(at, long_variants, edge_scale, inward if randf() < 0.75 else not inward)
	# Bên trong: rải ngẫu nhiên, giữ khoảng cách tối thiểu, to dài bé lẫn lộn
	var inner_r := _radius * inner_extent
	var want := roundi(PI * inner_r * inner_r * inner_density)
	var pts: Array[Vector2] = []
	var tries := 0
	while pts.size() < want and tries < want * 40:
		tries += 1
		var p := Vector2.from_angle(randf() * TAU) * sqrt(randf()) * inner_r
		if pts.all(func(o: Vector2) -> bool: return o.distance_to(p) >= inner_min_gap):
			pts.append(p)
	for p in pts:
		var k := randf()
		var pool := small_variants if k < small_ratio else (long_variants if k > 1.0 - long_ratio else mid_variants)
		_add_spike(p, pool, inner_scale, randf() < 0.5)


## Rễ dài đâm chéo qua người quái: hai cái phía trước bắt chéo nhau, một cái phía sau.
func _pierce(target: Node3D) -> void:
	var at := Vector2(target.global_position.x - global_position.x, target.global_position.z - global_position.z)
	for i in pierce_variants.size():
		var side := -1.0 if i % 2 == 0 else 1.0
		var front := 1.0 if i < 2 else -1.0      # +Z: phía camera
		var d := _add_spike(at + Vector2(side * pierce_offset.x, front * pierce_offset.y),
			[pierce_variants[i]], pierce_scale, side > 0.0)
		if not d.is_empty():
			d.delay = 0.0
			_rise_spike(d)


## at: vị trí so với tâm vùng (x, z). lean_left: ngả sang trái màn hình.
func _add_spike(at: Vector2, pool: Array[StringName], size: Vector2, lean_left: bool) -> Dictionary:
	if spike_frames == null or pool.is_empty():
		return {}
	var v: StringName = pool[randi() % pool.size()]
	var rise := StringName("rise_" + v)
	if not spike_frames.has_animation(rise):
		return {}
	var s := AnimatedSprite3D.new()
	s.sprite_frames = spike_frames
	s.animation = rise
	s.pixel_size = spike_pixel_size * randf_range(size.x, size.y)
	s.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	s.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	s.offset = Vector2(0.0, spike_base_px - spike_frames.get_frame_texture(rise, 0).get_size().y * 0.5)
	s.flip_h = lean_left
	s.material_override = spike_material
	s.visible = false
	add_child(s)
	s.global_position = Ground.snap(self, global_position + Vector3(at.x, 0.0, at.y), Ground.WORLD_MASK, 0.6, 1.5)
	var d := {sprite = s, variant = v, delay = rise_spread * minf(at.length() / _radius, 1.0)}
	_spikes.append(d)
	return d


func _rise_spike(d: Dictionary) -> void:
	await wait(d.delay)
	var s: AnimatedSprite3D = d.sprite
	if not is_instance_valid(s) or _withering:
		return
	s.visible = true
	s.play(StringName("rise_" + d.variant))
	await s.animation_finished
	if is_instance_valid(s) and not _withering:
		s.play(StringName("hold_" + d.variant))  # một khung: rễ đứng yên


## Trả về số giây tới khi héo xong.
func _wither() -> float:
	_withering = true
	var length := 0.1
	for d in _spikes:
		length = maxf(length, SkillEntity.anim_length(d.sprite, StringName("wither_" + d.variant)))
		_wither_spike(d)
	if _soil:
		_soil.create_tween().tween_property(_soil, ^"fade", 0.0, rise_spread + length)
	return rise_spread + length + 0.05


func _wither_spike(d: Dictionary) -> void:
	await wait(rise_spread - d.delay)            # mép héo trước, tâm héo sau
	var s: AnimatedSprite3D = d.sprite
	if not is_instance_valid(s):
		return
	s.visible = true
	s.play(StringName("wither_" + d.variant))
	s.animation_finished.connect(s.hide)
