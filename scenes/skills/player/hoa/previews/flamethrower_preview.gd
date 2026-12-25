class_name FlamethrowerPreview
extends SkillPreview

## Xem trước HOA-01 Phóng Hỏa: luồng lửa bùng ra, phun và quét nhẹ, rồi tắt.
## Hình lấy từ flamethrower.tscn.

## Đầu vòi lửa (chỗ tay người chơi).
@export var origin := Vector3(-2.5, 0.8, 0.0)
## Phun bao lâu (giây). Trong game lâu hơn.
@export var spray_time := 2.6
## Quét sang mỗi bên chừng này độ (trong game luồng lửa xoay theo con trỏ).
@export var sweep_degrees := 22.0

func _build() -> float:
	var src := _source as FlamethrowerSkill
	var stream := borrow(src.stream_scene) as Flamethrower if src else null
	if stream == null or stream.visual == null or stream.flame == null:
		push_warning("FlamethrowerPreview: cần FlamethrowerSkill có stream_scene")
		return 1.0
	at(0.0, _spray.bind(stream))
	return spray_time + Vfx.anim_length(stream.flame.sprite_frames, stream.end_anim)

func _spray(stream: Flamethrower) -> void:
	var v := stream.visual.duplicate() as Node3D
	var flame := v.get_node(stream.visual.get_path_to(stream.flame)) as AnimatedSprite3D
	var start_anim := stream.start_anim
	var loop_anim := stream.loop_anim
	var end_anim := stream.end_anim
	var toward := stream.toward_camera
	add_child(v)
	flame.animation_finished.connect(func() -> void:
		if flame.animation == start_anim:
			flame.play(loop_anim)
		else:
			v.queue_free())
	var step := func(k: float) -> void:
		var angle := deg_to_rad(sweep_degrees) * sin(k * TAU)
		Orient.face_along_ground(v, origin, Vector3.RIGHT.rotated(Vector3.UP, angle), toward)
	step.call(0.0)
	flame.play(start_anim)
	animate(v, spray_time, step).tween_callback(flame.play.bind(end_anim))
