class_name Vfx
extends RefCounted

## Hàm tiện ích dựng VFX pixel art từ SpriteFrames (assets/vfx/...).
## Quy ước sprite sheet VFX: vẽ nhìn ngang, hướng bay/quất là sang PHẢI.
## Hai cách đặt sprite trong thế giới topdown:
##  - billboard(): đứng trên mặt đất, luôn quay về camera (rễ, bãi gai, rừng gai).
##  - screen_aligned(): song song mặt phẳng camera, xoay theo hướng chiếu của một
##    vector trên màn hình (lá bay, roi dây leo).

const DEFAULT_PIXEL_SIZE := 0.0625            # 16 px / m, giống sprite nhân vật

## Tạo AnimatedSprite3D (chưa add vào tree).
## foot_offset_px: số pixel từ tâm frame xuống chân sprite (đặt chân trùng gốc node).
static func make_sprite(frames: SpriteFrames, anim: StringName, pixel_size := DEFAULT_PIXEL_SIZE,
		offset_px := Vector2.ZERO, billboard := true) -> AnimatedSprite3D:
	var s := AnimatedSprite3D.new()
	s.sprite_frames = frames
	s.animation = anim
	s.pixel_size = pixel_size
	s.offset = offset_px
	s.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	s.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	s.shaded = false
	s.double_sided = true
	s.billboard = BaseMaterial3D.BILLBOARD_ENABLED if billboard else BaseMaterial3D.BILLBOARD_DISABLED
	return s

## Cho mọi sprite đứng (billboard) trong node hiệu ứng vẽ đè lên trên, không bị thân quái
## (sprite billboard to, cùng chiều sâu) che mất. Sprite nằm dán đất (billboard tắt) giữ nguyên.
static func draw_on_top(node: Node) -> void:
	if node == null:
		return
	var list: Array[Node] = [node]
	list.append_array(node.find_children("*", "SpriteBase3D", true, false))
	for n in list:
		var s := n as SpriteBase3D
		if s and s.billboard != BaseMaterial3D.BILLBOARD_DISABLED:
			s.no_depth_test = true
			s.render_priority = 1

## Thêm sprite vào parent tại vị trí toàn cục và phát animation.
static func spawn(parent: Node, frames: SpriteFrames, anim: StringName, global_pos: Vector3,
		pixel_size := DEFAULT_PIXEL_SIZE, offset_px := Vector2.ZERO, billboard := true) -> AnimatedSprite3D:
	var s := make_sprite(frames, anim, pixel_size, offset_px, billboard)
	parent.add_child(s)
	s.global_position = global_pos
	s.play(anim)
	return s

## Phát một animation không lặp rồi tự hủy.
static func spawn_once(parent: Node, frames: SpriteFrames, anim: StringName, global_pos: Vector3,
		pixel_size := DEFAULT_PIXEL_SIZE, offset_px := Vector2.ZERO, billboard := true) -> AnimatedSprite3D:
	var s := spawn(parent, frames, anim, global_pos, pixel_size, offset_px, billboard)
	s.animation_finished.connect(s.queue_free)
	return s

## Xoay sprite (billboard tắt) song song với camera và hướng trục +X của sprite
## theo hướng chiếu của world_dir lên màn hình.
static func orient_to_screen(sprite: Node3D, world_dir: Vector3) -> void:
	var cam := sprite.get_viewport().get_camera_3d()
	if cam == null:
		return
	var cb := cam.global_basis
	var angle := atan2(world_dir.dot(cb.y), world_dir.dot(cb.x))
	sprite.global_basis = cb * Basis(Vector3.BACK, angle)

## Thời lượng (giây) của một animation trong SpriteFrames.
static func anim_length(frames: SpriteFrames, anim: StringName) -> float:
	var speed := frames.get_animation_speed(anim)
	if speed <= 0.0:
		return 0.0
	var total := 0.0
	for i in frames.get_frame_count(anim):
		total += frames.get_frame_duration(anim, i)
	return total / speed

## Cắt texture particle 12×12 thứ index trong file <mã>_particles.png (ô cách 16 px, lề 2 px).
static func particle_texture(sheet: Texture2D, index: int) -> AtlasTexture:
	var t := AtlasTexture.new()
	t.atlas = sheet
	t.region = Rect2(2 + index * 16, 2, 12, 12)
	return t

## Mesh + vật liệu của hạt, dùng chung cho mọi lần bắn cùng ảnh và cỡ (không tạo vật liệu mới giữa trận).
static var _particle_meshes := {}

static func particle_mesh(texture: Texture2D, size: float, on_top := false) -> QuadMesh:
	var key := [texture, size, on_top]
	if _particle_meshes.has(key):
		return _particle_meshes[key]
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = texture
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mat.no_depth_test = on_top
	var mesh := QuadMesh.new()
	mesh.size = Vector2(size, size)
	mesh.material = mat
	_particle_meshes[key] = mesh
	return mesh

## Bắn một chùm particle một lần rồi tự hủy (CPUParticles3D, billboard).
static func burst(parent: Node, texture: Texture2D, global_pos: Vector3, amount := 10,
		speed := 3.0, lifetime := 0.5, size := 0.25, gravity := -9.0) -> void:
	var p := CPUParticles3D.new()
	p.mesh = particle_mesh(texture, size)
	p.amount = amount
	p.lifetime = lifetime
	p.one_shot = true
	p.explosiveness = 1.0
	p.direction = Vector3.UP
	p.spread = 70.0
	p.initial_velocity_min = speed * 0.5
	p.initial_velocity_max = speed
	p.gravity = Vector3(0, gravity, 0)
	parent.add_child(p)
	p.global_position = global_pos
	p.emitting = true
	p.finished.connect(p.queue_free)

## Vệt lửa (effects/fire_fist_trail.tscn): tắt quầng sáng, chờ tia lửa còn lại rơi hết rồi xóa.
static func fade_trail(trail: Node3D) -> void:
	(trail.get_node(^"Glow") as Node3D).hide()
	var sparks := trail.get_node(^"Sparks") as CPUParticles3D
	sparks.emitting = false
	trail.create_tween().tween_callback(trail.queue_free).set_delay(sparks.lifetime)

## Một hạt bay từ from tới to (vd. đốm sinh lực Ký Sinh bay về người chơi).
static func fly_particle(parent: Node, texture: Texture2D, from: Vector3, to: Node3D,
		duration := 0.4, size := 0.3) -> void:
	var s := Sprite3D.new()
	s.texture = texture
	s.pixel_size = size / 12.0
	s.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	s.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	s.shaded = false
	s.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	parent.add_child(s)
	s.global_position = from
	var follow := func(t: float) -> void:
		if is_instance_valid(to):
			s.global_position = from.lerp(to.global_position + Vector3.UP * 0.8, t)
	var tw := s.create_tween()
	tw.tween_method(follow, 0.0, 1.0, duration).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_callback(s.queue_free)
