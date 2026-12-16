# res://scenes/skills/player/moc/instances/spike_trap.gd
class_name SpikeTrap
extends SkillEntity

## MOC-04 Bãi Gai: một trường gai tại chỗ hạt cắm đất.
##   1. Mọc: hạt cắm đất (impact), nền bãi nở (sprout → bed), gai nhỏ nhú lan từ tâm ra mép.
##      Gai nhỏ rải đều theo lưới lục giác (spike_spacing, tới idle_extent × R); gai phụ nằm giữa
##      các ô (tới pop_extent × R) chỉ hiện khi đâm. Cả bãi luôn có gai nên chỗ nào cũng đâm được.
##   2. Đâm: có quái dưới đất trong vùng → mọi gai trồi cao + gai phụ mọc, gây đòn (power,
##      knockback, knockup của SkillData: hất tung nhẹ, đẩy lùi) + Chậm (+ Gai ở Lv2).
##      Nghỉ rearm_time rồi còn quái thì đâm tiếp.
##   3a. Hết lifetime hoặc vượt số bãi tối đa: expire() → gai héo, nền mờ, tự xóa.
##   3b. burst() (nhấn lại lúc hồi chiêu): gai bùng cao nhất + cột gai giữa bãi, dừng hình,
##       đòn mạnh (burst_power) hất văng xa (burst_knockback / burst_knockup), rồi bãi biến mất.
## Bán kính = area_size.x (1,5 / 1,75 m).

@export_group("Trạng thái")
@export var slow_status: StatusData
## Lv2: mỗi lần đâm / bùng cắm thêm Gai.
@export var thorn_status: StatusData
@export var thorn_stacks_lv2 := 2

@export_group("Gai")
## MOC-04_thorn_frames.tres
@export var spike_frames: SpriteFrames
@export var spike_variants: Array[StringName] = [&"a", &"b", &"c"]
@export var spike_pixel_size := 0.025
## Hàng pixel của gốc gai trong ô 36×72.
@export var spike_base_px := 68.0
## Khoảng cách lưới gai (mét). Không đổi theo cấp: bãi to hơn thì nhiều gai hơn.
@export var spike_spacing := 0.55
## Gai nhỏ rải tới tỉ lệ này của bán kính.
@export_range(0.1, 1.0) var idle_extent := 0.88
## Gai phụ (chỉ hiện khi đâm) rải tới tỉ lệ này của bán kính.
@export_range(0.1, 1.0) var pop_extent := 0.8
@export_range(0.0, 1.0) var pop_chance := 0.75
## Độ lệch ngẫu nhiên khỏi lưới (mét).
@export var spike_jitter := 0.11
## Thời gian lan từ tâm ra mép khi gai mọc.
@export var grow_spread := 0.25
## Gai trồi không cùng lúc tuyệt đối: lệch tối đa (giây).
@export var stab_jitter := 0.04

@export_group("Nền bãi")
## Ảnh bed vẽ cho bán kính 1,5 m ở pixel_size 0.03125 (48 px).
@export var bed_design_radius := 1.5
@export var bed_pixel_size := 0.03125
@export var bed_height := 0.02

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
## Chớp sáng màn hình khi bùng (0 = tắt).
@export var burst_flash := 0.25
@export var burst_flash_color := Color(0.82, 1.0, 0.6)

@export_group("Tên animation")
@export var anim_sprout: StringName = &"sprout"
@export var anim_bed: StringName = &"bed"
@export var anim_bed_pulse: StringName = &"bed_pulse"
@export var anim_bed_fade: StringName = &"bed_fade"
@export var anim_burst_ground: StringName = &"burst_ground"
@export var anim_column: StringName = &"burst"
@export var anim_impact: StringName = &"seed_impact"

@export_group("Node trong scene")
@export var hit_area: HitArea3D
@export var bed: AnimatedSprite3D
@export var spikes_root: Node3D
## Cột gai lớn giữa bãi khi bùng (billboard, ẩn sẵn).
@export var column: AnimatedSprite3D
## Hạt cắm đất (billboard, chạy một lần lúc bãi sinh ra). Tùy chọn.
@export var impact: AnimatedSprite3D
## Hạt bắn lên mỗi lần đâm / bùng. Vùng phát tự khớp bán kính.
@export var bursts: Array[GPUParticles3D] = []

enum Phase { GROWING, ARMED, ENDING }

var _phase := Phase.GROWING
var _radius := 1.5
var _statuses: Array[StatusData] = []
var _spikes: Array[Dictionary] = []          # {sprite, variant, pop, delay}
var _next_stab := 0.0                        # mốc _clock được đâm tiếp
var _clock := 0.0

func _ready() -> void:
	var d := data as TrapSkillData
	_radius = maxf(area_size().x, 0.5)

	# Hiệu ứng mỗi lần đâm / bùng: Chậm, Lv2 thêm Gai
	if slow_status:
		_statuses.append(slow_status)
	if level >= 2 and thorn_status:
		for i in thorn_stacks_lv2:
			_statuses.append(thorn_status)
	if d:
		_statuses = d.apply_control_duration(_statuses, level)
	setup_hit_area(hit_area, data.get_power(level), _statuses)
	hit_area.ground_only = true                # gai nhỏ sát đất: quái bay không giẫm (bùng thì trúng, xem burst())
	fit_hit_area(hit_area)
	_setup_bed()
	_setup_bursts()
	_build_spikes()
	if column:
		column.visible = false
	if impact and impact.sprite_frames and impact.sprite_frames.has_animation(anim_impact):
		impact.visible = true
		impact.play(anim_impact)
		impact.animation_finished.connect(impact.hide, CONNECT_ONE_SHOT)

	var lifetime: float = d.get_lifetime(level) if d else 10.0
	get_tree().create_timer(lifetime, false).timeout.connect(expire)

	# 1. Mọc
	bed.play(anim_sprout)
	for s in _spikes:
		if not s.pop:
			_grow_spike(s)
	await bed.animation_finished
	if _phase != Phase.GROWING or not still_valid():
		return
	bed.play(anim_bed)
	_phase = Phase.ARMED
	_next_stab = 0.0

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

# =================== Đâm ===================

func _stab() -> void:
	var d := data as TrapSkillData
	_next_stab = _clock + (d.rearm_time if d else 1.0)
	AudioManager.play_at(&"MOC-04_stab", global_position)      # gai đâm khi có địch giẫm
	for s in _spikes:
		_play_spike(s, &"pop_" if s.pop else &"stab_", randf() * stab_jitter)
	_pulse_bed()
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

func _pulse_bed() -> void:
	if not bed.sprite_frames.has_animation(anim_bed_pulse):
		return
	bed.play(anim_bed_pulse)
	await bed.animation_finished
	if _phase == Phase.ARMED and is_instance_valid(bed) and bed.animation == anim_bed_pulse:
		bed.play(anim_bed)

# =================== Bùng ===================

func burst() -> void:
	if _phase == Phase.ENDING:
		return
	_phase = Phase.ENDING
	var d := data as SpikeTrapSkillData
	AudioManager.play_at(&"MOC-04_burst", global_position)     # nhấn lại: bùng gai
	for s in _spikes:
		_play_spike(s, &"burst_", randf() * stab_jitter * 1.5)
	if column and column.sprite_frames and column.sprite_frames.has_animation(anim_column):
		column.visible = true
		column.play(anim_column)
	if bed.sprite_frames.has_animation(anim_burst_ground):
		bed.play(anim_burst_ground)
	_restart_bursts()
	await wait(burst_hit_delay)
	if not still_valid():
		return
	hit_area.power = d.get_burst_power(level) if d else data.get_power(level) * 1.5
	hit_area.knockback_force = d.get_burst_knockback(level) if d else 9.0
	hit_area.knockup_force = d.get_burst_knockup(level) if d else 9.0
	hit_area.knockback_origin = global_position
	hit_area.ground_only = false               # gai bùng cao + cột gai: trúng cả quái bay
	var n := hit_area.hit_once()
	shake_camera(burst_shake_strength, burst_shake_time)
	if burst_flash > 0.0:
		ScreenFX.flash(burst_flash, 0.25, burst_flash_color)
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
		if s.pop:
			(s.sprite as AnimatedSprite3D).visible = false
		else:
			_play_spike(s, &"wither_", (s.delay as float) * 0.5)
	if bed.sprite_frames.has_animation(anim_bed_fade):
		bed.play(anim_bed_fade)
	await wait(maxf(_longest(&"wither_") + grow_spread * 0.5, SkillEntity.anim_length(bed, anim_bed_fade)) + 0.05)
	queue_free()

# =================== Gai ===================

func _build_spikes() -> void:
	if spike_frames == null or spikes_root == null or spike_variants.is_empty():
		return
	var row_h := spike_spacing * 0.866
	var n := ceili(_radius / spike_spacing) + 1
	var idx := 0
	for j in range(-n, n + 1):
		for i in range(-n, n + 1):
			var bx := (i + (j & 1) * 0.5) * spike_spacing
			var bz := j * row_h
			var p := Vector2(bx, bz) + _jitter(spike_jitter)
			if p.length() <= _radius * idle_extent:
				_add_spike(p, false, idx)
				idx += 1
			var q := Vector2(bx + spike_spacing * 0.5, bz + row_h * 0.5) + _jitter(spike_jitter * 0.7)
			if q.length() <= _radius * pop_extent and randf() < pop_chance:
				_add_spike(q, true, idx)
				idx += 1

func _jitter(r: float) -> Vector2:
	return Vector2(randf_range(-r, r), randf_range(-r, r))

func _add_spike(p: Vector2, pop: bool, idx: int) -> void:
	var v: StringName = spike_variants[randi() % spike_variants.size()]
	var probe := StringName("idle_" + v)
	if not spike_frames.has_animation(probe):
		return
	var cell_h := spike_frames.get_frame_texture(probe, 0).get_size().y
	var s := AnimatedSprite3D.new()
	s.sprite_frames = spike_frames
	s.pixel_size = spike_pixel_size
	s.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	s.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	s.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	s.shaded = false
	s.centered = true
	s.offset = Vector2(0.0, spike_base_px - cell_h * 0.5)   # gốc gai trùng gốc node
	s.flip_h = idx % 2 == 1
	s.position = Vector3(p.x, 0.0, p.y)
	s.visible = false
	spikes_root.add_child(s)
	var dn := clampf(p.length() / _radius, 0.0, 1.0)
	_spikes.append({sprite = s, variant = v, pop = pop, delay = grow_spread * dn})

func _grow_spike(s: Dictionary) -> void:
	await wait(s.delay)
	var sp: AnimatedSprite3D = s.sprite
	if not is_instance_valid(sp) or _phase == Phase.ENDING:
		return
	sp.visible = true
	sp.play(StringName("grow_" + s.variant))
	await sp.animation_finished
	_to_idle(s)

## Chạy anim prefix + kiểu gai sau delay. Gai thường: stab xong về idle; gai phụ: pop xong ẩn.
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
	elif prefix == &"pop_" or prefix == &"burst_" or prefix == &"wither_":
		sp.visible = false

func _to_idle(s: Dictionary) -> void:
	var sp: AnimatedSprite3D = s.sprite
	if not is_instance_valid(sp) or _phase == Phase.ENDING:
		return
	var idle := StringName("idle_" + s.variant)
	sp.play(idle)
	sp.frame = randi() % maxi(1, sp.sprite_frames.get_frame_count(idle))   # lệch nhịp cho đỡ đều

## Anim dài nhất trong các kiểu gai với tiền tố cho trước (giây).
func _longest(prefix: StringName) -> float:
	var t := 0.0
	if spike_frames:
		for v in spike_variants:
			var anim := StringName(prefix + v)
			if spike_frames.has_animation(anim):
				var c := spike_frames.get_frame_count(anim)
				t = maxf(t, c / maxf(spike_frames.get_animation_speed(anim), 1.0))
	return t + stab_jitter * 1.5

# =================== Nền + hạt ===================

func _setup_bed() -> void:
	lay_flat(bed, bed_height)
	bed.pixel_size = bed_pixel_size * _radius / bed_design_radius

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
