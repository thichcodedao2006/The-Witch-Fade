class_name FlameChargePreview
extends SkillPreview

## Xem trước HOA-02 Hỏa Tốc: đất nứt ở điểm xuất phát, vệt lửa chạy dọc đường lướt, nổ ở cuối đường.
## Không có người lướt nên chỉ thấy lửa. Hình và thông số lấy từ FlameChargeSkill và flame_trail.tscn.

## Vệt lửa cháy bao lâu sau vụ nổ (giây). Trong game lâu hơn.
@export var burn_time := 1.5

const DIR := Vector3.RIGHT

var _src: FlameChargeSkill
var _trail: FlameTrail
var _flames: Array[AnimatedSprite3D] = []
var _start := Vector3.ZERO
var _next_puff := 0.0
var _next_flame := 0.0

func _build() -> float:
	_flames.clear()
	_next_puff = 0.0
	_next_flame = 0.0
	var d := data as FlameChargeSkillData
	_src = _source as FlameChargeSkill
	_trail = borrow(_src.trail_scene) as FlameTrail if _src else null
	if d == null or _trail == null or _src.frames == null or _trail.frames == null:
		push_warning("FlameChargePreview: cần FlameChargeSkillData, frames và trail_scene")
		return 1.0
	var dist := d.get_distance(level)
	_start = -DIR * (dist + d.blast_forward) * 0.5
	var dash := dist / maxf(d.dash_speed, 0.1)
	var hit := dash + _src.bash_impact_time
	at(0.0, _kick_off)
	at(0.0, _dash.bind(dist, dash))
	at(hit, _blast.bind(_start + DIR * (dist + d.blast_forward), d.get_blast_radius(level)))
	at(hit + burn_time, _put_out)
	return hit + burn_time + _trail.end_spread + Vfx.anim_length(_trail.frames, _trail.end_anim)

func _kick_off() -> void:
	_flat(FlameChargeSkill.ANIM_CRACK, _start, _src.crack_scale, _src.crack_hold, _src.crack_fade)
	_once(FlameChargeSkill.ANIM_KICK, _start, _src.kick_offset)

func _dash(dist: float, time: float) -> void:
	var runner := Node3D.new()                   # chỉ để giữ tween
	add_child(runner)
	animate(runner, time, func(k: float) -> void:
		while _next_puff <= dist * k:
			_puff(_next_puff)
			_next_puff += maxf(_src.puff_spacing, 0.05)
		while _next_flame <= dist * k:
			_flame(_next_flame)
			_next_flame += maxf(_trail.flame_spacing, 0.05)).tween_callback(runner.queue_free)

func _puff(x: float) -> void:
	var j := _src.puff_jitter
	var s := _once(FlameChargeSkill.ANIM_PUFF, _start + DIR * x + Vector3(randf_range(-j, j),
		randf_range(_src.puff_height.x, _src.puff_height.y), randf_range(-j, j)), Vector2.ZERO)
	if s:
		s.scale = Vector3.ONE * randf_range(_src.puff_scale.x, _src.puff_scale.y)
		s.flip_h = randf() < 0.5

func _flame(x: float) -> void:
	var start_anim := _trail.start_anim
	var loop_anim := _trail.loop_anim
	var side := Vector3.BACK * randf_range(-_trail.side_jitter, _trail.side_jitter)
	var s := Vfx.spawn(self, _trail.frames, start_anim, _start + DIR * x + side,
		_trail.pixel_size, _trail.flame_offset)
	s.alpha_cut = SpriteBase3D.ALPHA_CUT_DISABLED
	s.flip_h = randf() < 0.5
	s.scale = Vector3.ONE * randf_range(_trail.flame_scale.x, _trail.flame_scale.y)
	s.animation_finished.connect(func() -> void:
		if s.animation == start_anim:
			s.play(loop_anim)
			s.frame = randi() % maxi(s.sprite_frames.get_frame_count(loop_anim), 1)
		else:
			s.hide())
	_flames.append(s)

func _blast(center: Vector3, radius: float) -> void:
	_flat(FlameChargeSkill.ANIM_BLAST_GROUND, center, radius / 2.0 * _src.blast_ground_scale,
		_src.blast_ground_hold, _src.blast_ground_fade)
	_once(FlameChargeSkill.ANIM_BLAST, center, _src.blast_offset)

func _put_out() -> void:
	for s in _flames:
		s.create_tween().tween_callback(s.play.bind(_trail.end_anim)).set_delay(randf() * _trail.end_spread)

# ---------- Nội bộ ----------

func _once(anim: StringName, pos: Vector3, offset: Vector2) -> AnimatedSprite3D:
	if not _src.frames.has_animation(anim):
		return null
	var s := Vfx.spawn_once(self, _src.frames, anim, pos, _src.pixel_size, offset)
	s.alpha_cut = SpriteBase3D.ALPHA_CUT_DISABLED
	return s

## Hình nhìn từ trên xuống: nằm phẳng, chạy hết, giữ khung cuối rồi mờ dần.
func _flat(anim: StringName, pos: Vector3, size: float, hold: float, fade: float) -> void:
	if not _src.frames.has_animation(anim):
		return
	var s := Vfx.make_sprite(_src.frames, anim, _src.pixel_size, Vector2.ZERO, false)
	s.axis = Vector3.AXIS_Y
	s.alpha_cut = SpriteBase3D.ALPHA_CUT_DISABLED
	s.render_priority = -1
	add_child(s)
	s.position = pos + Vector3.UP * 0.02
	s.scale = Vector3.ONE * size
	s.play(anim)
	var tw := s.create_tween()
	tw.tween_interval(Vfx.anim_length(_src.frames, anim) + hold)
	tw.tween_property(s, ^"modulate:a", 0.0, fade)
	tw.tween_callback(s.queue_free)
