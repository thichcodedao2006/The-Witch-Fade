# res://scenes/skills/player/moc/instances/spike_trap.gd
class_name SpikeTrap
extends SkillEntity

## MOC-04 Bãi Gai: một trường gai tại chỗ hạt cắm đất.
##   1. Mọc: hạt cắm đất (impact), nền đất nở, gai nhú lan từ tâm ra mép, mầm non mọc quanh mép.
##      Gai rải dày theo lưới so le (spike_spacing, row_spacing), lúc nghỉ chỉ nhú ngọn sát đất.
##      Hào quang xanh và hạt, lá non bay lên báo bãi hồi máu; sáng hơn khi người chơi đứng trong.
##   2. Đâm: có quái dưới đất trong vùng → mọi gai trồi cao, gây đòn (power, knockback, knockup của
##      SkillData: hất tung nhẹ, đẩy lùi) + Chậm + Gai. Nghỉ rearm_time rồi còn quái thì đâm tiếp.
##   3a. Hết lifetime hoặc vượt số bãi tối đa: expire() → gai héo, nền mờ, tự xóa.
##   3b. burst() (nhấn lại lúc hồi chiêu): gai bùng cao nhất, dừng hình, đòn mạnh (burst_power)
##       hất văng xa (burst_knockback / burst_knockup), rồi bãi biến mất.
## Gai sát người chơi luôn thấp hơn (caster_clear_*) để không che nhân vật.
## Bán kính = area_size.x (1,5 / 1,75 m). Hồi máu và Vững do SpikeTrapSkill xử lý.

@export_group("Trạng thái")
@export var slow_status: StatusData
## Mỗi lần đâm / bùng cắm thêm Gai, số tầng theo SpikeTrapSkillData.thorn_stacks.
@export var thorn_status: StatusData

@export_group("Gai")
## MOC-04_spikes_frames.tres (sheet bảng màu, phải đi kèm spike_material).
@export var spike_frames: SpriteFrames
## Vật liệu tra bảng màu (hit_flash_palette), có dịch độ sâu như sprite quái.
@export var spike_material: Material
@export var spike_variants: Array[StringName] = [&"a", &"b", &"c"]
## Bụi gai to: một bụi giữa bãi, thỉnh thoảng thêm vài bụi (big_chance).
@export var big_variant: StringName = &"d"
@export_range(0.0, 1.0) var big_chance := 0.15
@export var sprout_variants: Array[StringName] = [&"sprout_a", &"sprout_b"]
## Số mầm non quanh mép (bán kính 1,5 m).
@export var sprout_count := 11
@export var spike_pixel_size := 0.0234375
## Gốc gai nằm dưới TÂM ô bao nhiêu pixel. Tính từ tâm vì sheet bảng màu đã cắt viền.
@export var spike_base_below_center := 38.0
## Khoảng cách lưới gai: trong một hàng và giữa hai hàng (mét). Bãi to hơn thì nhiều gai hơn.
@export var spike_spacing := 0.46
@export var row_spacing := 0.4
## Gai rải tới tỉ lệ này của bán kính.
@export_range(0.1, 1.0) var spike_extent := 0.9
## Độ lệch ngẫu nhiên khỏi lưới (mét).
@export var spike_jitter := 0.07
## Thời gian lan từ tâm ra mép khi gai mọc.
@export var grow_spread := 0.25
## Gai trồi không cùng lúc tuyệt đối: lệch tối đa (giây).
@export var stab_jitter := 0.04
## Gai cách người chơi dưới chừng này (mét) thì không trồi khi đâm / chỉ trồi nửa chừng khi bùng.
@export var caster_clear_stab := 0.42
@export var caster_clear_burst := 0.62

@export_group("Nền bãi")
## Bán kính (pixel) của mảng đất trong ảnh nền.
@export var bed_radius_px := 64.0
@export var bed_height := 0.02
@export var bed_grow_time := 0.35
## Từ lúc hạt cắm đất tới lúc bãi đâm được, hồi máu được.
@export var arm_time := 0.5

@export_group("Đâm (thường)")
## Chờ từ lúc gai bắt đầu trồi tới lúc gây đòn (gai chạm đỉnh).
@export var stab_hit_delay := 0.05
@export var stab_shake_strength := 0.05
@export var stab_shake_time := 0.08

@export_group("Bùng (nhấn lại)")
## Chờ từ lúc bùng tới lúc gây đòn (gai cao nhất, khung 2 của burst_* ở 18 fps).
@export var burst_hit_delay := 0.11
@export var burst_hitstop := 0.13
@export var burst_shake_strength := 0.22
@export var burst_shake_time := 0.28

@export_group("Tên animation")
@export var anim_impact: StringName = &"seed_impact"

@export_group("Node trong scene")
@export var hit_area: HitArea3D
@export var bed: Sprite3D
@export var spikes_root: Node3D
@export var aura: HealAura
## Hạt xanh và lá non bay lên. amount đặt cho bán kính 1,5 m.
@export var motes: GPUParticles3D
## Hạt cắm đất (billboard, chạy một lần lúc bãi sinh ra). Tùy chọn.
@export var impact: AnimatedSprite3D
## Hạt bắn lên mỗi lần đâm / bùng. Vùng phát tự khớp bán kính.
@export var bursts: Array[GPUParticles3D] = []

enum Phase { GROWING, ARMED, ENDING }

var _phase := Phase.GROWING
var _radius := 1.5
var _statuses: Array[StatusData] = []
var _spikes: Array[Dictionary] = []          # {sprite, variant, sprout, delay}
var _next_stab := 0.0                        # mốc _clock được đâm tiếp
var _clock := 0.0

func _ready() -> void:
	if data == null:                           # ShaderPrewarm dựng bãi trống lúc màn hình tải
		_show_for_prewarm()
		return
	var d := data as SpikeTrapSkillData
	_radius = maxf(area_size().x, 0.5)

	# Hiệu ứng mỗi lần đâm / bùng: Chậm + Gai
	if slow_status:
		_statuses.append(slow_status)
	if thorn_status and d:
		for i in d.get_thorn_stacks(level):
			_statuses.append(thorn_status)
	if d:
		_statuses = d.apply_control_duration(_statuses, level)
	setup_hit_area(hit_area, data.get_power(level), _statuses)
	hit_area.ground_only = true                # gai nhỏ sát đất: quái bay không giẫm (bùng thì trúng, xem burst())
	fit_hit_area(hit_area)
	_setup_bed()
	_setup_bursts()
	_setup_motes()
	_build_spikes()
	_build_sprouts()
	if impact and impact.sprite_frames and impact.sprite_frames.has_animation(anim_impact):
		impact.visible = true
		impact.play(anim_impact)
		impact.animation_finished.connect(impact.hide, CONNECT_ONE_SHOT)

	var lifetime: float = d.get_lifetime(level) if d else 10.0
	get_tree().create_timer(lifetime, false).timeout.connect(expire)

	# 1. Mọc
	for s in _spikes:
		_grow_spike(s)
	if aura:
		aura.build(_radius)
		aura.show_aura(arm_time)
	await wait(arm_time)
	if _phase != Phase.GROWING or not still_valid():
		return
	_phase = Phase.ARMED
	_next_stab = 0.0

## Không có dữ liệu skill: chỉ bật hình (hào quang, hạt, bụi) để shader được dịch sẵn, không gây đòn.
func _show_for_prewarm() -> void:
	hit_area.monitoring = false
	if aura:
		aura.build(_radius)
		aura.show_aura(0.0)
	if motes:
		motes.emitting = true
	_restart_bursts()

func _physics_process(delta: float) -> void:
	_clock += delta
	if _phase != Phase.ARMED or _clock < _next_stab:
		return
	for a in hit_area.get_overlapping_areas():
		if hit_area.can_reach(a):
			_stab()
			return

# =================== API cho SpikeTrapSkill ===================

## Bãi còn dùng được (chưa tàn / chưa bùng).
func is_active() -> bool:
	return _phase != Phase.ENDING

## Bãi đã mọc xong (người chơi đứng trong mới được Vững).
func is_grown() -> bool:
	return _phase == Phase.ARMED

## Điểm (toạ độ thế giới) có nằm trong bãi không (đo ngang, lệch cao dưới 1,2 m).
func contains(point: Vector3) -> bool:
	var dv := point - global_position
	return absf(dv.y) < 1.2 and Vector2(dv.x, dv.z).length() <= _radius

## Người chơi đang đứng trong bãi: hào quang sáng hơn.
func set_occupied(on: bool) -> void:
	if aura:
		aura.set_occupied(on)

# =================== Đâm ===================

func _stab() -> void:
	var d := data as TrapSkillData
	_next_stab = _clock + (d.rearm_time if d else 1.0)
	AudioManager.play_at(&"MOC-04_stab", global_position)      # gai đâm khi có địch giẫm
	for s in _spikes:
		if not s.sprout and not _near_caster(s, caster_clear_stab):
			_play_spike(s, &"stab_", randf() * stab_jitter)
	_restart_bursts()
	await wait(stab_hit_delay)
	if _phase != Phase.ARMED or not still_valid():
		return
	hit_area.power = data.get_power(level)
	hit_area.knockback_force = data.get_knockback(level)
	hit_area.knockup_force = data.get_knockup(level)
	hit_area.knockback_origin = global_position
	if hit_area.hit_once() > 0:
		shake_camera(stab_shake_strength, stab_shake_time)

# =================== Bùng ===================

func burst() -> void:
	if _phase == Phase.ENDING:
		return
	_phase = Phase.ENDING
	var d := data as SpikeTrapSkillData
	AudioManager.play_at(&"MOC-04_burst", global_position)     # nhấn lại: bùng gai
	for s in _spikes:
		if s.sprout:
			_play_spike(s, &"wither_", 0.4)
		else:
			_play_spike(s, &"low_" if _near_caster(s, caster_clear_burst) else &"burst_", randf() * stab_jitter * 1.5)
	_restart_bursts()
	_fade_ground(0.55)
	await wait(burst_hit_delay)
	if not still_valid():
		return
	hit_area.power = d.get_burst_power(level) if d else data.get_power(level) * 1.5
	hit_area.knockback_force = d.get_burst_knockback(level) if d else 9.0
	hit_area.knockup_force = d.get_burst_knockup(level) if d else 9.0
	hit_area.knockback_origin = global_position
	hit_area.ground_only = false               # gai bùng cao: trúng cả quái bay
	var n := hit_area.hit_once()
	shake_camera(burst_shake_strength, burst_shake_time)
	if n > 0 and burst_hitstop > 0.0:
		ScreenFX.hitstop(burst_hitstop)
	await wait(_longest(&"burst_") - burst_hit_delay + 0.05)
	queue_free()

# =================== Tàn ===================

## Hết thời gian, hoặc bộ thi triển gọi khi vượt số bãi tối đa.
func expire() -> void:
	if _phase == Phase.ENDING or not is_inside_tree():
		return
	_phase = Phase.ENDING
	hit_area.set_deferred(&"monitoring", false)
	for s in _spikes:
		_play_spike(s, &"wither_", minf(s.delay, grow_spread) * 0.5)
	_fade_ground(0.1)
	await wait(_longest(&"wither_") + grow_spread * 0.5 + 0.05)
	queue_free()

# =================== Gai ===================

func _build_spikes() -> void:
	if spike_frames == null or spikes_root == null or spike_variants.is_empty():
		return
	var n := ceili(_radius / minf(spike_spacing, row_spacing)) + 1
	for j in range(-n, n + 1):
		for i in range(-n, n + 1):
			var center := i == 0 and j == 0
			var p := Vector2((i + (j & 1) * 0.5) * spike_spacing, j * row_spacing)
			if not center:
				p += Vector2(randf_range(-spike_jitter, spike_jitter), randf_range(-spike_jitter, spike_jitter))
			if p.length() > _radius * spike_extent:
				continue
			var big := center or (p.length() < _radius * 0.63 and randf() < big_chance)
			_add_spike(p, big_variant if big else spike_variants[randi() % spike_variants.size()], false,
				grow_spread * p.length() / _radius)

## Mầm non hai lá quanh mép, mọc lác đác sau gai.
func _build_sprouts() -> void:
	if spike_frames == null or spikes_root == null or sprout_variants.is_empty():
		return
	var n := roundi(sprout_count * _radius / 1.5)
	for i in n:
		var p := Vector2.from_angle(TAU * i / n + randf() * 0.35) * (_radius + randf_range(0.1, 0.26))
		_add_spike(p, sprout_variants[i % sprout_variants.size()], true, randf_range(0.3, 1.1))

func _add_spike(p: Vector2, v: StringName, sprout: bool, delay: float) -> void:
	if not spike_frames.has_animation(StringName("idle_" + v)):
		return
	var s := AnimatedSprite3D.new()
	s.sprite_frames = spike_frames
	s.animation = StringName("idle_" + v)
	s.pixel_size = spike_pixel_size
	s.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	s.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	s.material_override = spike_material
	s.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	s.offset = Vector2(0.0, spike_base_below_center)        # gốc gai trùng gốc node
	s.flip_h = randf() < 0.5
	s.position = Vector3(p.x, 0.0, p.y)
	s.visible = false
	spikes_root.add_child(s)
	_spikes.append({sprite = s, variant = v, sprout = sprout, delay = delay})

func _near_caster(s: Dictionary, dist: float) -> bool:
	if not is_instance_valid(caster):
		return false
	var dv: Vector3 = (s.sprite as Node3D).global_position - caster.global_position
	return Vector2(dv.x, dv.z).length() < dist

func _grow_spike(s: Dictionary) -> void:
	await wait(s.delay)
	var sp: AnimatedSprite3D = s.sprite
	if not is_instance_valid(sp) or _phase == Phase.ENDING:
		return
	sp.visible = true
	sp.play(StringName("grow_" + s.variant))
	await sp.animation_finished
	_to_idle(s)

## Chạy anim prefix + kiểu gai sau delay. Đâm xong về idle; bùng / héo xong thì ẩn.
func _play_spike(s: Dictionary, prefix: StringName, delay: float) -> void:
	if delay > 0.0:
		await wait(delay)
	var sp: AnimatedSprite3D = s.sprite
	if not is_instance_valid(sp):
		return
	var anim := StringName(prefix + s.variant)
	if not sp.sprite_frames.has_animation(anim):
		return
	sp.visible = true
	sp.play(anim)
	await sp.animation_finished
	if not is_instance_valid(sp) or sp.animation != anim:
		return                                 # đã bị anim khác (bùng / héo) chen ngang
	if prefix == &"stab_" and _phase == Phase.ARMED:
		_to_idle(s)
	elif prefix != &"stab_":
		sp.visible = false

func _to_idle(s: Dictionary) -> void:
	var sp: AnimatedSprite3D = s.sprite
	if is_instance_valid(sp) and _phase != Phase.ENDING:
		sp.play(StringName("idle_" + s.variant))          # một khung, đứng yên

## Anim dài nhất trong các kiểu gai với tiền tố cho trước (giây).
func _longest(prefix: StringName) -> float:
	var t := 0.0
	for s in _spikes:
		t = maxf(t, SkillEntity.anim_length(s.sprite, StringName(prefix + s.variant)))
	return t + stab_jitter * 1.5

# =================== Nền + hạt ===================

func _setup_bed() -> void:
	lay_flat(bed, bed_height)
	bed.pixel_size = _radius / bed_radius_px
	bed.create_tween().tween_property(bed, ^"scale", Vector3.ONE, bed_grow_time) \
		.from(Vector3(0.15, 1.0, 0.15)).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)

func _setup_motes() -> void:
	if motes == null:
		return
	var m := motes.process_material.duplicate() as ParticleProcessMaterial
	m.emission_ring_radius = _radius
	motes.process_material = m
	motes.material_override = motes.material_override.duplicate()     # mờ dần riêng từng bãi
	motes.amount = roundi(motes.amount * pow(_radius / 1.5, 2.0))
	motes.emitting = true

## Bãi kết thúc: hào quang, hạt tắt ngay; nền đất mờ dần sau delay giây.
func _fade_ground(delay: float) -> void:
	if aura:
		aura.hide_aura()
	if motes:
		motes.emitting = false
		motes.create_tween().tween_property(motes.material_override, ^"albedo_color:a", 0.0, 0.4)
	bed.create_tween().tween_property(bed, ^"modulate:a", 0.0, 0.3).set_delay(delay)

func _setup_bursts() -> void:
	for p in bursts:
		if p.process_material is ParticleProcessMaterial:
			var m := p.process_material.duplicate() as ParticleProcessMaterial
			m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
			m.emission_box_extents = Vector3(_radius * 0.8, 0.05, _radius * 0.8)
			p.process_material = m

func _restart_bursts() -> void:
	for p in bursts:
		p.restart()
