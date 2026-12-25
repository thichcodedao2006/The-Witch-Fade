class_name RootBindPreview
extends SkillPreview

## Xem trước MOC-02 Rễ Trói: vòng báo chạy hết, rễ đâm kín vùng, đứng yên rồi rút xuống.
## Cách rải rễ giống RootRise (cùng thông số đọc từ root_rise.tscn), bỏ phần trúng đòn.

## Rễ đứng yên bằng chừng này lần thời gian trói thật, để vòng lặp gọn.
@export_range(0.1, 1.0) var hold_ratio := 0.55

var _rise: RootRise
var _radius := 3.0
var _spikes: Array[Dictionary] = []          # {sprite, variant, delay}
var _soil: RootGroundMark

func _build() -> float:
	_spikes.clear()
	var d := data as AreaSkillData
	var src := _source as RootBindSkill
	_rise = borrow(SkillData.pick(src.zone_scenes, level)) as RootRise if src else null
	if d == null or _rise == null or _rise.spike_frames == null:
		push_warning("RootBindPreview: cần AreaSkillData và RootRise có spike_frames")
		return 1.0
	_radius = maxf(d.get_area_size(level).x, 0.5)
	var delay := d.get_delay(level)
	var hold := d.get_control_duration(level) * hold_ratio
	at(0.0, _warn.bind(delay))
	at(delay, _erupt)
	at(delay + hold, _wither)
	return delay + hold + _rise.rise_spread + Vfx.anim_length(_rise.spike_frames, &"wither_a")

func _warn(delay: float) -> void:
	var ring := RootGroundMark.new()
	add_child(ring)
	ring.add_disc(_radius, 0.1, 1.0)
	ring.add_ring(_radius)
	ring.commit()
	ring.ahead = 0.45
	ring.grow = 0.0
	var tw := ring.create_tween()
	tw.tween_property(ring, ^"grow", 1.0, maxf(delay, 0.01))
	tw.tween_callback(ring.fade_out.bind(0.25))

func _erupt() -> void:
	_soil = RootGroundMark.new()
	add_child(_soil)
	_soil.add_disc(_radius, 0.4)
	_soil.commit()
	_soil.create_tween().tween_property(_soil, ^"fade", 1.0, 0.15).from(0.0)
	if _rise.burst:
		_rise._radius = _radius
		_rise._setup_burst()
		var burst := _rise.burst
		adopt(burst)
		burst.restart()

	# Quanh mép: rễ dài, phần lớn ngả vào trong
	var n := maxi(6, roundi(TAU * _radius / _rise.edge_spacing))
	for i in n:
		var p := Vector2.from_angle(TAU * (i + randf_range(-0.2, 0.2)) / n) * _radius * randf_range(0.88, 0.98)
		_add_spike(p, _rise.long_variants, _rise.edge_scale, (p.x > 0.0) == (randf() < 0.75))
	# Bên trong: rải ngẫu nhiên, giữ khoảng cách tối thiểu
	var inner := _radius * _rise.inner_extent
	var want := roundi(PI * inner * inner * _rise.inner_density)
	var pts: Array[Vector2] = []
	var tries := 0
	while pts.size() < want and tries < want * 40:
		tries += 1
		var p := Vector2.from_angle(randf() * TAU) * sqrt(randf()) * inner
		if pts.all(func(o: Vector2) -> bool: return o.distance_to(p) >= _rise.inner_min_gap):
			pts.append(p)
	for p in pts:
		var k := randf()
		var pool := _rise.mid_variants
		if k < _rise.small_ratio:
			pool = _rise.small_variants
		elif k > 1.0 - _rise.long_ratio:
			pool = _rise.long_variants
		_add_spike(p, pool, _rise.inner_scale, randf() < 0.5)

func _add_spike(p: Vector2, pool: Array[StringName], size: Vector2, lean_left: bool) -> void:
	if pool.is_empty():
		return
	var frames := _rise.spike_frames
	var v: StringName = pool.pick_random()
	var rise_anim := StringName("rise_" + v)
	if not frames.has_animation(rise_anim):
		return
	var s := Vfx.make_sprite(frames, rise_anim, _rise.spike_pixel_size * randf_range(size.x, size.y),
		Vector2(0.0, _rise.spike_base_px - frames.get_frame_texture(rise_anim, 0).get_size().y * 0.5))
	s.flip_h = lean_left
	s.material_override = _rise.spike_material
	s.visible = false
	add_child(s)
	s.position = Vector3(p.x, 0.0, p.y)
	s.animation_finished.connect(func() -> void:
		if s.animation == rise_anim:
			s.play(StringName("hold_" + v))
		elif s.animation == StringName("wither_" + v):
			s.hide())
	var delay := _rise.rise_spread * minf(p.length() / _radius, 1.0)
	_spikes.append({"sprite": s, "variant": v, "delay": delay})
	_play(s, rise_anim, delay)

func _wither() -> void:
	_soil.create_tween().tween_property(_soil, ^"fade", 0.0, 0.5)
	for d in _spikes:                            # mép héo trước, tâm héo sau
		_play(d.sprite, StringName("wither_" + d.variant), _rise.rise_spread - d.delay)

func _play(s: AnimatedSprite3D, anim: StringName, delay: float) -> void:
	s.create_tween().tween_callback(func() -> void:
		s.show()
		s.play(anim)).set_delay(maxf(delay, 0.0))
