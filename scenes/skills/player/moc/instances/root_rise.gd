# res://scenes/skills/player/moc/instances/root_rise.gd
class_name RootRise
extends SkillEntity

## MOC-02 Rễ Trói: vùng rễ gai mọc KÍN tại điểm nhắm (AreaSkill sinh sau delay).
##   1. rise: gai trồi lan từ tâm ra mép (rise_spread giây). Mọi quái đất đang chạm vùng
##            nhận đòn + Trói (bind_status) suốt thời gian rễ tồn tại.
##   2. sau wall_delay: cả vùng thành khối cản đặc (wall, lớp Constants.Layers.SKILL_WALL).
##            Quái đang chồng lên khối lúc bật được miễn va chạm riêng (không bị đẩy văng).
##            Quái đất bên ngoài không đi vào được; người chơi và quái bay không va lớp này.
##   3. wither: gỡ Trói, tắt khối cản, gai héo lan từ mép vào tâm, nền rễ mờ, tự xóa.
## Bán kính = area_size.x; thời gian tồn tại = control_duration của AreaSkillData (4 / 5 s).
## Boss / mini-boss (StatusComponent.is_boss, tức EnemyData.is_boss) theo 3 cờ trong nhóm "Boss".

@export_group("Trạng thái")
## Trói rễ (blocks_movement, boss_rule NORMAL). duration bị ghi đè bằng thời gian tồn tại của rễ.
@export var bind_status: StatusData

@export_group("Boss / mini-boss")
## Boss nhận sát thương khi rễ trồi.
@export var boss_takes_damage := true
## Boss bị Trói như quái thường.
@export var boss_bound := false
## Khối cản chặn boss. false: boss đi xuyên rễ.
@export var boss_blocked := true

@export_group("Gai")
@export var spike_frames: SpriteFrames
## Hậu tố kiểu gai trong spike_frames (rise_a, hold_a, wither_a…).
@export var spike_variants: Array[StringName] = [&"a", &"b", &"c"]
@export var spike_pixel_size := 0.03125
## Toạ độ y (pixel) của gốc gai trong ô sheet.
@export var spike_base_px := 54.0
## Khoảng cách giữa hai gai liền nhau quanh mép (mét).
@export var edge_spacing := 0.78
## Số gai bên trong trên mỗi m² (preview: 3,6).
@export var inner_density := 3.6
## Khoảng cách tối thiểu giữa hai gai bên trong (mét).
@export var inner_min_gap := 0.48
## Gai bên trong rải tới tỉ lệ này của bán kính.
@export_range(0.1, 1.0) var inner_extent := 0.86
## Tỉ lệ cỡ gai bên trong (ngẫu nhiên trong khoảng x..y).
@export var inner_scale := Vector2(0.62, 1.0)
## Thời gian lan từ tâm ra mép khi trồi (và từ mép vào tâm khi héo).
@export var rise_spread := 0.12

@export_group("Nền rễ")
## Bán kính (mét) mà ảnh bed được vẽ cho: 64 px ở pixel_size 0.03125 = 2 m.
@export var bed_design_radius := 2.0
@export var bed_pixel_size := 0.03125
@export var bed_height := 0.02

@export_group("Khối cản")
@export var wall_height := 2.0
## Bật khối cản sau khi rễ trồi bao lâu (giây).
@export var wall_delay := 0.1
## Lớp thân quái để tìm quái đang chồng lên khối cản (mặc định lớp 4 "enemy" = 8).
@export_flags_3d_physics var body_mask := 8

@export_group("Tên animation")
@export var anim_rise_prefix := "rise_"
@export var anim_hold_prefix := "hold_"
@export var anim_wither_prefix := "wither_"
@export var anim_bed: StringName = &"bed"
@export var anim_bed_fade: StringName = &"bed_fade"

@export_group("Cảm giác trúng đòn")
@export var hitstop_time := 0.08
@export var shake_strength := 0.08
@export var shake_time := 0.12

@export_group("Node trong scene")
@export var hit_area: HitArea3D
@export var bed: AnimatedSprite3D
@export var wall: StaticBody3D
@export var wall_shape: CollisionShape3D
@export var spikes_root: Node3D
## Hạt đất / vụn gỗ bắn lên khi rễ trồi. Vùng phát tự khớp bán kính.
@export var bursts: Array[GPUParticles3D] = []

var _radius := 2.0
var _lifetime := 4.0
var _bind: StatusData
var _spikes: Array[Dictionary] = []          # {sprite, variant, delay}
var _bound: Array[StatusComponent] = []
var _excepted: Array[PhysicsBody3D] = []
var _wall_on := false
var _released := false
var _scan_left := 0.0

func _ready() -> void:
	var d := data as AreaSkillData
	_radius = maxf(area_size().x, 0.5)
	var cd: float = d.get_control_duration(level) if d else 0.0
	_lifetime = cd if cd > 0.0 else 4.0
	if bind_status:
		_bind = bind_status.duplicate()
		_bind.duration = _lifetime + 0.5      # giới hạn an toàn; code tự gỡ lúc rễ héo

	setup_hit_area(hit_area, data.get_power(level))
	hit_area.ground_only = false               # rễ trồi cao: quái bay thấp cũng bị đâm / trói
	fit_hit_area(hit_area)
	_setup_wall()
	_setup_bed()
	_setup_bursts()
	_build_spikes()

	# 1. Trồi
	AudioManager.play_at(&"MOC-04_burst", global_position)     # gai rễ đâm lên (dùng chung tiếng bùng gai)
	bed.play(anim_bed)
	for s in _spikes:
		_rise_spike(s)
	for p in bursts:
		p.restart()
	await wait_physics()                       # chờ vùng va chạm cập nhật chồng lấn
	if not still_valid():
		return
	_strike()

	# 2. Khối cản
	await wait(wall_delay)
	if not still_valid():
		return
	_enable_wall()

	# 3. Đứng
	await wait(_lifetime - wall_delay)
	if not still_valid():
		return

	# 4. Héo
	_release()
	var wither_len := 0.0
	for s in _spikes:
		_wither_spike(s)
		wither_len = maxf(wither_len, SkillEntity.anim_length(s.sprite, StringName(anim_wither_prefix + s.variant)))
	if bed.sprite_frames and bed.sprite_frames.has_animation(anim_bed_fade):
		bed.play(anim_bed_fade)
	await wait(rise_spread + maxf(wither_len, SkillEntity.anim_length(bed, anim_bed_fade)) + 0.05)
	queue_free()

func _exit_tree() -> void:
	_release()                                 # bị gỡ giữa chừng: không để quái kẹt Trói / miễn va chạm

func _physics_process(delta: float) -> void:
	if not _wall_on or boss_blocked:
		return
	# Boss đi xuyên rễ: cứ 0,15 s tìm boss lại gần để miễn va chạm
	_scan_left -= delta
	if _scan_left > 0.0:
		return
	_scan_left = 0.15
	for b in _bodies_in(_radius + 1.5):
		if _is_boss(b):
			_except(b)

# =================== Đòn + Trói ===================

func _strike() -> void:
	var hit_any := false
	for a in hit_area.get_overlapping_areas():
		if not hit_area.can_reach(a):
			continue                           # chính mình, quái bay
		var target := a.owner as Node3D
		if target == null or target == caster:
			continue
		var boss := _is_boss(target)
		if (not boss or boss_takes_damage) and hit_area.hit(a):
			hit_any = true
		if _bind and (not boss or boss_bound):
			var st := target.get(&"status") as StatusComponent
			if st and not _bound.has(st):
				st.apply(_bind, caster)
				_bound.append(st)
	if hit_any:
		shake_camera(shake_strength, shake_time)
		if hitstop_time > 0.0:
			ScreenFX.hitstop(hitstop_time)

func _is_boss(node: Node) -> bool:
	var st := node.get(&"status") as StatusComponent
	return st != null and st.is_boss

# =================== Khối cản ===================

func _setup_wall() -> void:
	if wall == null or wall_shape == null:
		return
	wall.collision_layer = 0
	wall.collision_mask = 0
	wall.set_collision_layer_value(Constants.Layers.SKILL_WALL, true)
	var cyl := CylinderShape3D.new()
	cyl.radius = _radius
	cyl.height = wall_height
	wall_shape.shape = cyl
	wall_shape.position = Vector3(0.0, wall_height * 0.5, 0.0)
	wall_shape.disabled = true

func _enable_wall() -> void:
	if wall == null or wall_shape == null:
		return
	# Ai đang chồng lên khối lúc bật (đã bị Trói, boss không bị Trói…): miễn va chạm, không bị đẩy văng
	for b in _bodies_in(_radius + 0.05):
		_except(b)
	wall_shape.set_deferred(&"disabled", false)
	_wall_on = true

func _except(body: PhysicsBody3D) -> void:
	if body == null or _excepted.has(body):
		return
	body.add_collision_exception_with(wall)
	_excepted.append(body)

## Thân quái (body_mask) chạm khối trụ bán kính radius quanh tâm vùng.
func _bodies_in(radius: float) -> Array[PhysicsBody3D]:
	var out: Array[PhysicsBody3D] = []
	var cyl := CylinderShape3D.new()
	cyl.radius = radius
	cyl.height = wall_height
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = cyl
	q.transform = Transform3D(Basis(), global_position + Vector3.UP * wall_height * 0.5)
	q.collision_mask = body_mask
	q.collide_with_areas = false
	q.collide_with_bodies = true
	for h in get_world_3d().direct_space_state.intersect_shape(q, 64):
		var b := h.collider as PhysicsBody3D
		if b and b != caster and b != wall and not out.has(b):
			out.append(b)
	return out

func _release() -> void:
	if _released:
		return
	_released = true
	_wall_on = false
	for st in _bound:
		if is_instance_valid(st) and _bind:
			st.remove(_bind.id)
	_bound.clear()
	if wall_shape:
		wall_shape.set_deferred(&"disabled", true)
	for b in _excepted:
		if is_instance_valid(b) and is_instance_valid(wall):
			b.remove_collision_exception_with(wall)
	_excepted.clear()

# =================== Hình ảnh ===================

func _setup_bed() -> void:
	lay_flat(bed, bed_height)
	bed.pixel_size = bed_pixel_size * _radius / bed_design_radius

func _setup_bursts() -> void:
	for p in bursts:
		if p.process_material is ParticleProcessMaterial:
			var m := p.process_material.duplicate() as ParticleProcessMaterial
			m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
			m.emission_box_extents = Vector3(_radius * 0.85, 0.05, _radius * 0.85)
			p.process_material = m

func _build_spikes() -> void:
	if spike_frames == null or spikes_root == null or spike_variants.is_empty():
		return
	# Quanh mép: cách đều
	var n_edge := maxi(6, roundi(TAU * _radius / edge_spacing))
	for i in n_edge:
		var a := TAU * i / n_edge
		_add_spike(Vector3(cos(a), 0.0, sin(a)) * _radius, 1.0, i)
	# Bên trong: rải ngẫu nhiên, giữ khoảng cách tối thiểu (mật độ không đổi theo cấp)
	var inner_r := _radius * inner_extent
	var want := roundi(PI * inner_r * inner_r * inner_density)
	var pts: Array[Vector2] = []
	var tries := 0
	while pts.size() < want and tries < want * 60:
		tries += 1
		var p := Vector2.from_angle(randf() * TAU) * sqrt(randf()) * inner_r
		var ok := true
		for q in pts:
			if q.distance_to(p) < inner_min_gap:
				ok = false
				break
		if ok:
			pts.append(p)
	for k in pts.size():
		_add_spike(Vector3(pts[k].x, 0.0, pts[k].y), randf_range(inner_scale.x, inner_scale.y), n_edge + k)

func _add_spike(pos: Vector3, sc: float, idx: int) -> void:
	var v: StringName = spike_variants[randi() % spike_variants.size()]
	var rise := StringName(anim_rise_prefix + v)
	if not spike_frames.has_animation(rise):
		return
	var cell_h := spike_frames.get_frame_texture(rise, 0).get_size().y
	var s := AnimatedSprite3D.new()
	s.sprite_frames = spike_frames
	s.pixel_size = spike_pixel_size * sc
	s.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	s.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	s.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	s.centered = true
	s.offset = Vector2(0.0, spike_base_px - cell_h * 0.5)   # gốc gai trùng gốc node
	s.flip_h = idx % 2 == 1
	s.position = pos
	s.visible = false
	spikes_root.add_child(s)
	var dn := Vector2(pos.x, pos.z).length() / _radius
	_spikes.append({sprite = s, variant = v, delay = rise_spread * clampf(dn, 0.0, 1.0)})

func _rise_spike(s: Dictionary) -> void:
	await wait(s.delay)
	var sp: AnimatedSprite3D = s.sprite
	if not is_instance_valid(sp) or _released:
		return
	sp.visible = true
	sp.play(StringName(anim_rise_prefix + s.variant))
	await sp.animation_finished
	if not is_instance_valid(sp) or _released:
		return
	var hold := StringName(anim_hold_prefix + s.variant)
	sp.play(hold)
	sp.frame = randi() % maxi(1, sp.sprite_frames.get_frame_count(hold))   # lệch nhịp cho đỡ đều

func _wither_spike(s: Dictionary) -> void:
	await wait(rise_spread - s.delay)          # mép héo trước, tâm héo sau
	var sp: AnimatedSprite3D = s.sprite
	if not is_instance_valid(sp):
		return
	sp.visible = true
	sp.play(StringName(anim_wither_prefix + s.variant))
