class_name SpikeTrapPreview
extends SkillPreview

## Xem trước MOC-04 Bãi Gai: hạt bay tới cắm đất, bãi mọc, gai đâm hai lần, rồi bùng gai.
## Nền, gai, hào quang lấy từ spike_trap.tscn; bỏ phần gây đòn và hồi máu.

## Chỗ hạt được búng ra, so với tâm bãi.
@export var throw_from := Vector3(-3.0, 0.9, 0.0)
## Bãi đứng yên bao lâu trước mỗi lần đâm / bùng (giây).
@export var rest_time := 0.8

var _trap: SpikeTrap
var _radius := 1.5
var _spikes: Array[Dictionary] = []          # {sprite, variant, sprout, delay}, do SpikeTrap dựng
var _aura: HealAura

func _build() -> float:
	var d := data as SpikeTrapSkillData
	var src := _source as SpikeTrapSkill
	_trap = borrow(SkillData.pick(src.trap_scenes, level)) as SpikeTrap if src else null
	if d == null or _trap == null or _trap.spike_frames == null or src.throw_scene == null:
		push_warning("SpikeTrapPreview: cần SpikeTrapSkillData, SpikeTrap và throw_scene")
		return 1.0
	_radius = maxf(d.get_area_size(level).x, 0.5)
	_trap._radius = _radius
	_trap._build_spikes()                        # chỉ thêm sprite vào spikes_root, không cần ở trong cây
	_trap._build_sprouts()
	_trap._setup_bursts()
	_spikes = _trap._spikes.duplicate()

	var seed_node := borrow(src.throw_scene) as ThrowArc
	var land := clampf(Vector2(throw_from.x, throw_from.z).length() / seed_node.speed,
		seed_node.min_flight_time, seed_node.max_flight_time)
	var stab := land + _trap.arm_time + rest_time
	at(0.0, _throw.bind(seed_node))
	at(land, _plant)
	at(stab, _stab)
	at(stab + rest_time, _stab)
	at(stab + rest_time * 2.0, _burst)
	return stab + rest_time * 2.0 + 0.9

func _throw(seed_node: ThrowArc) -> void:
	adopt(seed_node)
	seed_node.launch(throw_from, Vector3.ZERO)

func _plant() -> void:
	var bed := _trap.bed
	adopt(bed)
	_trap.lay_flat(bed, _trap.bed_height)
	bed.pixel_size = _radius / _trap.bed_radius_px
	bed.create_tween().tween_property(bed, ^"scale", Vector3.ONE, _trap.bed_grow_time) \
		.from(Vector3(0.15, 1.0, 0.15)).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)

	var impact := _trap.impact
	if impact:
		adopt(impact)
		impact.visible = true
		impact.animation_finished.connect(impact.hide)
		impact.play(_trap.anim_impact)
	for p in _trap.bursts:
		adopt(p)
	if _trap.motes:
		adopt(_trap.motes)
		_trap._setup_motes()

	_aura = HealAura.new()
	add_child(_aura)
	_aura.position.y = 0.03
	_aura.build(_radius)
	_aura.show_aura(_trap.arm_time)

	adopt(_trap.spikes_root)
	for s in _spikes:
		_watch(s)
		_play(s, "grow_", s.delay)

## Mọc / đâm xong thì về đứng yên, bùng / héo xong thì ẩn.
func _watch(s: Dictionary) -> void:
	var sp: AnimatedSprite3D = s.sprite
	sp.animation_finished.connect(func() -> void:
		var anim := String(sp.animation)
		if anim.begins_with("grow_") or anim.begins_with("stab_"):
			sp.play(StringName("idle_" + s.variant))
		elif not anim.begins_with("idle_"):
			sp.hide())

func _stab() -> void:
	for s in _spikes:
		if not s.sprout:
			_play(s, "stab_", randf() * _trap.stab_jitter)
	for p in _trap.bursts:
		p.restart()

func _burst() -> void:
	for s in _spikes:
		if s.sprout:
			_play(s, "wither_", 0.4)
		else:
			_play(s, "burst_", randf() * _trap.stab_jitter * 1.5)
	for p in _trap.bursts:
		p.restart()
	_aura.hide_aura()
	if _trap.motes:
		_trap.motes.emitting = false
		_trap.motes.create_tween().tween_property(_trap.motes.material_override, ^"albedo_color:a", 0.0, 0.4)
	var bed := _trap.bed
	bed.create_tween().tween_property(bed, ^"modulate:a", 0.0, 0.3).set_delay(0.55)

func _play(s: Dictionary, prefix: String, delay: float) -> void:
	var sp: AnimatedSprite3D = s.sprite
	var anim := StringName(prefix + s.variant)
	if not sp.sprite_frames.has_animation(anim):
		return
	sp.create_tween().tween_callback(func() -> void:
		sp.show()
		sp.play(anim)).set_delay(delay)
