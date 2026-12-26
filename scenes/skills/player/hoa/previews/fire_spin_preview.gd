class_name FireSpinPreview
extends SkillPreview

## Xem trước HOA-03 Lốc Lửa: vòng lửa dựng lên, xoay, rồi tắt.
## Vòng đất và các cột lửa do chính FireSpin dựng; bỏ phần gây đòn.

## Lốc cháy bằng chừng này lần thời gian thật, để vòng lặp gọn.
@export_range(0.1, 1.0) var burn_ratio := 0.75

var _spin: FireSpin
var _pillars: Array[AnimatedSprite3D] = []

func _build() -> float:
	var d := data as FireSpinSkillData
	var src := _source as FireSpinSkill
	_spin = borrow(src.spin_scene) as FireSpin if src else null
	if d == null or _spin == null or _spin.ground == null or _spin.pillar_frames == null:
		push_warning("FireSpinPreview: cần FireSpinSkillData và FireSpin có ground, pillar_frames")
		return 1.0
	_spin._radius = d.get_radius(level)
	_spin._build_pillars()                       # chỉ thêm sprite con, không cần ở trong cây
	_spin._apply_radius()
	_pillars = _spin._pillars.duplicate()
	var burn := d.get_duration(level) * burn_ratio
	at(0.0, _rise.bind(burn))
	at(burn, _fade)
	return burn + maxf(Vfx.anim_length(_spin.ground.sprite_frames, _spin.fade_anim),
		_spin.fade_spread + Vfx.anim_length(_spin.pillar_frames, _spin.fade_anim))

func _rise(burn: float) -> void:
	adopt(_spin.ground)
	_run(_spin.ground)
	_spin.ground.play(_spin.rise_anim)

	var root := _spin._pillar_root
	adopt(root)
	var turn := deg_to_rad(_spin.spin_speed) * (burn + 1.0)
	animate(root, burn + 1.0, func(k: float) -> void: root.rotation.y = turn * k)
	for i in _pillars.size():
		var p := _pillars[i]
		_run(p)
		p.create_tween().tween_callback(func() -> void:
			p.show()
			p.play(_spin.rise_anim)).set_delay(_spin.rise_sweep * i / _pillars.size())

## rise xong thì lặp loop, fade xong thì ẩn.
func _run(s: AnimatedSprite3D) -> void:
	var rise_anim := _spin.rise_anim
	var loop_anim := _spin.loop_anim
	s.animation_finished.connect(func() -> void:
		if s.animation == rise_anim:
			s.play(loop_anim)
			s.frame = randi() % maxi(s.sprite_frames.get_frame_count(loop_anim), 1)
		else:
			s.hide())

func _fade() -> void:
	_spin.ground.play(_spin.fade_anim)
	for p in _pillars:
		p.create_tween().tween_callback(p.play.bind(_spin.fade_anim)).set_delay(randf() * _spin.fade_spread)
