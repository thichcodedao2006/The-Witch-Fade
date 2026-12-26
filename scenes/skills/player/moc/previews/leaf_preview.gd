class_name LeafPreview
extends SkillPreview

## Xem trước MOC-00 Lá Phi Đao: đủ các nhịp trong LeafSkillData.steps, bay sang phải.
## Hình lấy từ chính các scene mà LeafCastSkill dùng, số liệu lấy từ data.

## Điểm lá bay ra (cao gần bằng CastPoint của người chơi).
@export var origin := Vector3(-3.5, 0.9, 0.0)
## Nghỉ thêm sau mỗi nhịp để nhìn rõ từng đòn (giây).
@export var step_gap := 0.3

const DIR := Vector3.RIGHT

func _build() -> float:
	var d := data as LeafSkillData
	var src := _source as LeafCastSkill
	if d == null or src == null:
		push_warning("LeafPreview: cần LeafSkillData và LeafCastSkill")
		return 1.0
	var t := 0.0
	for step in d.steps:
		match step.kind:
			LeafComboStep.Kind.FAN:
				at(t, _fan.bind(d, step, src))
				t += d.get_range(level) / _speed_of(_leaf_scene(src))
			LeafComboStep.Kind.ARC:
				at(t, _arc.bind(step, src))
				t += _arc_time(step) + 0.3                     # chờ vụ chạm
			LeafComboStep.Kind.WHIRL:
				at(t, _whirl.bind(step, src))
				t += step.whirl_duration + 0.5                 # chờ lốc tan
		t += step_gap
	return t

# ---------- Từng kiểu nhịp ----------

func _fan(d: LeafSkillData, step: LeafComboStep, src: LeafCastSkill) -> void:
	spawn_effect(src.fire_effect, origin, 0.3)
	var count := step.get_projectile_count(level)
	var reach := d.get_range(level)
	var time := reach / _speed_of(_leaf_scene(src))
	for i in count:
		var angle := deg_to_rad(step.spread_degrees * (i - (count - 1) * 0.5))
		var dir := DIR.rotated(Vector3.UP, angle)
		_fly(_leaf_scene(src), time, func(k: float) -> Vector3: return origin + dir * reach * k)

func _arc(step: LeafComboStep, src: LeafCastSkill) -> void:
	spawn_effect(src.fire_effect, origin, 0.3)
	var end := origin + DIR * step.arc_distance
	var time := _arc_time(step)
	for s: float in [-1.0, 1.0]:
		var mid := (origin + end) * 0.5 + DIR.cross(Vector3.UP) * step.arc_bulge * s
		_fly(src.arc_scene, time, func(k: float) -> Vector3:
			return origin.lerp(mid, k).lerp(mid.lerp(end, k), k))   # Bezier bậc hai như LeafArc
	create_tween().tween_callback(spawn_effect.bind(src.clash_effect, end, 0.45)).set_delay(time)

func _whirl(step: LeafComboStep, src: LeafCastSkill) -> void:
	spawn_effect(src.fire_effect, origin, 0.3)
	if src.whirl_scene == null:
		return
	var w := src.whirl_scene.instantiate() as LeafWhirl
	var s := w.sprite.duplicate() as AnimatedSprite3D
	var start_anim := w.start_anim
	var loop_anim := w.loop_anim
	var end_anim := w.end_anim
	w.free()
	add_child(s)
	var from := Vector3(origin.x + step.whirl_offset, s.position.y, origin.z)
	s.position = from
	s.animation_finished.connect(func() -> void:
		if s.animation == start_anim:
			s.play(loop_anim)
		else:
			s.queue_free())
	s.play(start_anim)
	var tw := animate(s, step.whirl_duration, func(k: float) -> void:
		s.position = from + DIR * step.whirl_speed * step.whirl_duration * k)
	tw.tween_callback(s.play.bind(end_anim))

# ---------- Nội bộ ----------

## Bay một lá: chỉ lấy node Visual của scene đạn, bỏ phần va chạm.
func _fly(scene: PackedScene, time: float, path: Callable) -> void:
	if scene == null:
		return
	var p := scene.instantiate() as Projectile3D
	var v := p.visual.duplicate() as Node3D
	var toward := p.toward_camera
	var upright := p.keep_upright
	p.free()
	var keep_scale := v.scale
	add_child(v)
	var step := func(k: float) -> void:
		var pos: Vector3 = path.call(k)
		var ahead: Vector3 = path.call(k + 0.01)
		Orient.face_screen(v, pos, ahead - pos, toward, upright, keep_scale)
	step.call(0.0)
	animate(v, time, step).tween_callback(v.queue_free)

func _leaf_scene(src: LeafCastSkill) -> PackedScene:
	return SkillData.pick(src.projectile_scenes, level)

func _speed_of(scene: PackedScene) -> float:
	if scene == null:
		return 18.0
	var p := scene.instantiate() as Projectile3D
	var v := p.speed
	p.free()
	return maxf(v, 0.1)

## Cùng cách ước lượng độ dài với LeafArc.setup_arc().
func _arc_time(step: LeafComboStep) -> float:
	var half := Vector2(step.arc_distance * 0.5, step.arc_bulge).length()
	return (step.arc_distance + half * 2.0) * 0.5 / maxf(step.arc_speed, 0.1)
