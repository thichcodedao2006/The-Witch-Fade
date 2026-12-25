class_name HellfirePreview
extends SkillPreview

## Xem trước HOA-07 Viêm Đế: chỉ quả cầu lửa lao xuống, nổ và hố nứt cháy.
## Bỏ nghi thức và các vũng lửa văng xa cho gọn khung.

## Chỗ cầu chờ trước khi rơi, so với điểm nổ (độ cao lấy theo orb_height của chiêu).
@export var start_offset := Vector3(-3.5, 0.0, 0.0)
## Cầu lơ lửng bao lâu trước khi rơi (giây).
@export var hover_time := 0.7
## Hố nứt hiện bao lâu (giây). Trong game lâu hơn, ở đây rút ngắn để vòng lặp gọn.
@export var crater_time := 1.6
@export var flame_count := 12

## Bán kính hình crack_* ở scale 1 (như HellfireSkill._spawn_zone).
const CRACK_ART_RADIUS := 4.5

func _build() -> float:
	var d := data as HellfireSkillData
	var src := _source as HellfireSkill
	if d == null or src == null or src.frames == null:
		push_warning("HellfirePreview: cần HellfireSkillData và HellfireSkill có frames")
		return 1.0
	var hit := hover_time + d.fall_time
	at(0.0, _drop.bind(d, src))
	at(hit, _explode.bind(d, src))
	return hit + crater_time + Vfx.anim_length(src.frames, &"crack_end")

func _drop(d: HellfireSkillData, src: HellfireSkill) -> void:
	var from := start_offset + Vector3.UP * src.orb_height
	var to := Vector3.UP * 0.5
	var orb := Vfx.spawn(self, src.frames, &"orb_loop", from, src.pixel_size)
	orb.scale = Vector3.ONE * src.orb_scale
	if src.spark_texture:
		orb.add_child(src._make_sparks())
	var tw := orb.create_tween()
	tw.tween_interval(hover_time)
	tw.tween_method(func(k: float) -> void:
		orb.position = from.lerp(to, k * k)
		orb.scale = Vector3.ONE * src.orb_scale * (1.0 - 0.25 * k * k), 0.0, 1.0, d.fall_time)
	tw.tween_callback(orb.queue_free)

func _explode(d: HellfireSkillData, src: HellfireSkill) -> void:
	var r := d.get_radius(level)
	var boom := Vfx.spawn_once(self, src.frames, &"impact", Vector3.ZERO, src.pixel_size, src.impact_offset)
	boom.alpha_cut = SpriteBase3D.ALPHA_CUT_DISABLED          # giữ khói mờ
	boom.scale = Vector3.ONE * src.impact_scale * r / maxf(src.impact_art_radius, 0.01)

	# Hố nứt nằm phẳng trên đất: mở → lặp → tắt
	var crack := Vfx.make_sprite(src.frames, &"crack_open", src.pixel_size, Vector2.ZERO, false)
	crack.alpha_cut = SpriteBase3D.ALPHA_CUT_DISABLED
	crack.render_priority = -1
	crack.axis = Vector3.AXIS_Y
	add_child(crack)
	crack.position.y = 0.02
	crack.scale = Vector3.ONE * r / CRACK_ART_RADIUS
	crack.animation_finished.connect(func() -> void:
		if crack.animation == &"crack_open":
			crack.play(&"crack_loop")
		else:
			crack.queue_free())
	crack.play(&"crack_open")

	var flames: Array[AnimatedSprite3D] = []
	for i in flame_count:
		var a := randf() * TAU
		var dist := sqrt(randf()) * r * 0.85
		var f := Vfx.spawn(self, src.frames, &"ember", Vector3(cos(a) * dist, 0.0, sin(a) * dist),
			src.pixel_size, Vector2(0, 6))
		f.scale = Vector3.ONE * 2.0 * randf_range(0.8, 1.2)
		f.frame = randi() % maxi(src.frames.get_frame_count(&"ember"), 1)
		flames.append(f)

	crack.create_tween().tween_callback(func() -> void:
		for f in flames:
			f.queue_free()
		crack.play(&"crack_end")).set_delay(crater_time)
