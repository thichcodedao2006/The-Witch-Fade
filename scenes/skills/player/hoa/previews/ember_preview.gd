class_name EmberPreview
extends SkillPreview

## Xem trước HOA-00 Tàn Lửa: đủ các nhịp trong EmberSkillData.steps, bay sang phải rồi nổ.
## Hình lấy từ ember.tscn, số viên / góc / cỡ đạn lấy từ data.

## Điểm lửa bay ra (cao gần bằng CastPoint của người chơi).
@export var origin := Vector3(-3.9, 0.9, 0.0)
## Đạn nổ sau quãng này (m), như lúc trúng quái. Tầm thật xa hơn khung nhìn.
@export var hit_distance := 5.6
## Độ cao gốc hiệu ứng nổ (vòng sóng lửa nằm sát đất).
@export var blast_height := 0.1
## Nghỉ sau mỗi nhịp để nhìn rõ từng đòn (giây).
@export var step_gap := 0.35

func _build() -> float:
	var d := data as EmberSkillData
	var src := _source as EmberSkill
	var scene: PackedScene = SkillData.pick(src.projectile_scenes, level) if src else null
	if d == null or scene == null:
		push_warning("EmberPreview: cần EmberSkillData và projectile_scenes")
		return 1.0
	var t := 0.0
	for step in d.steps:
		t += step.windup
		var ember := borrow(step.projectile_scene if step.projectile_scene else scene) as Ember
		if step.visual_scale > 1.0:
			ember.empower(step.visual_scale)
		at(t, _fire.bind(step, ember))
		t += hit_distance / maxf(ember.speed, 0.1) + step_gap
	return t + 0.2

func _fire(step: EmberComboStep, ember: Ember) -> void:
	var count := maxi(step.projectile_count, 1)
	for i in count:
		var angle := deg_to_rad(step.spread_degrees * (i - (count - 1) * 0.5))
		_fly(ember, Vector3.RIGHT.rotated(Vector3.UP, angle))

func _fly(ember: Ember, dir: Vector3) -> void:
	var v := ember.visual.duplicate() as Node3D
	var keep_scale := v.scale
	var toward := ember.toward_camera
	var upright := ember.keep_upright
	var blast := ember.hit_effect
	add_child(v)
	var step := func(k: float) -> void:
		Orient.face_screen(v, origin + dir * hit_distance * k, dir, toward, upright, keep_scale)
	step.call(0.0)
	var end := origin + dir * hit_distance
	animate(v, hit_distance / maxf(ember.speed, 0.1), step).tween_callback(func() -> void:
		spawn_effect(blast, Vector3(end.x, blast_height, end.z), 0.45)
		v.queue_free())
