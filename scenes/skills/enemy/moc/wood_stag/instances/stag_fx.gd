class_name StagFx
extends RefCounted

## Tra và phát VFX MH-* của Mộc Hươu (assets/monsters/moc/wood_stag/vfx_mh/).
## Mã gốc (vd. "SLASH-B") + giai đoạn → biến thể _p1/_p2/_p3; thiếu biến thể của giai đoạn
## đang đánh thì lấy giai đoạn gần nhất. Mọi SpriteFrames có animation "play" (WALL thêm rise/hold/retract).
## offset của sprite đưa điểm neo của hiệu ứng về gốc node (vfx_mh.json).

const DIR := "res://assets/monsters/moc/wood_stag/vfx_mh/"

static var _meta: Dictionary = {}
static var _frames: Dictionary = {}

static func _load_meta() -> void:
	if not _meta.is_empty():
		return
	var f := FileAccess.open(DIR + "vfx_mh.json", FileAccess.READ)
	if f == null:
		push_warning("StagFx: thiếu %svfx_mh.json" % DIR)
		return
	var d: Variant = JSON.parse_string(f.get_as_text())
	if d is Dictionary:
		_meta = d

## phase: 0 = GĐ1, 1 = GĐ2, 2 = GĐ3.
static func code(base: String, phase: int) -> String:
	_load_meta()
	var want := "%s_p%d" % [base, phase + 1]
	if _meta.has(want):
		return want
	if _meta.has(base):
		return base
	for d in [1, 2]:
		for p in [phase + 1 - d, phase + 1 + d]:
			var c := "%s_p%d" % [base, p]
			if _meta.has(c):
				return c
	push_warning("StagFx: không có VFX MH-%s" % base)
	return ""

static func meta(c: String) -> Dictionary:
	_load_meta()
	return _meta.get(c, {})

static func frames(c: String) -> SpriteFrames:
	if c == "":
		return null
	if not _frames.has(c):
		_frames[c] = load(DIR + "MH-%s_frames.tres" % c)
	return _frames[c]

static func offset(c: String) -> Vector2:
	var o: Array = meta(c).get("offset", [0, 0])
	return Vector2(o[0], o[1])

## Sprite chưa thêm vào cây. px = pixel_size thật (pixel_size boss × hệ số).
static func make(base: String, phase: int, px: float, anim := &"play") -> AnimatedSprite3D:
	var c := code(base, phase)
	var fr := frames(c)
	if fr == null:
		return null
	var s := Vfx.make_sprite(fr, anim, px, offset(c), true)
	s.alpha_cut = SpriteBase3D.ALPHA_CUT_DISABLED
	s.sorting_offset = 1.0
	s.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return s

## Phát tại pos. Hiệu ứng không lặp tự hủy khi hết; hiệu ứng lặp cần life > 0 (giây) để tự tắt dần.
static func spawn(parent: Node, base: String, phase: int, pos: Vector3, px: float,
		flip := false, life := 0.0, anim := &"play") -> AnimatedSprite3D:
	var s := make(base, phase, px, anim)
	if s == null or parent == null:
		return null
	parent.add_child(s)
	s.global_position = pos
	s.flip_h = flip
	s.play(anim)
	if life > 0.0:
		fade_out(s, life, 0.25)
	elif not s.sprite_frames.get_animation_loop(anim):
		s.animation_finished.connect(s.queue_free)
	return s

## Hiệu ứng dạng vòng / vết nứt vẽ từ trên xuống (mã ART-*G), dán phẳng xuống mặt đất tại pos:
## tắt billboard, xoay nằm ngang (mặt ảnh hướng lên), nhích lên 3 cm để không chìm vào sàn.
static func spawn_ground(parent: Node, base: String, phase: int, pos: Vector3, px: float,
		life := 0.0, anim := &"play") -> AnimatedSprite3D:
	var s := make(base, phase, px, anim)
	if s == null or parent == null:
		return null
	s.billboard = BaseMaterial3D.BILLBOARD_DISABLED
	s.sorting_offset = 0.0
	parent.add_child(s)
	s.global_basis = Basis(Vector3.RIGHT, -PI * 0.5)
	s.global_position = pos + Vector3.UP * 0.03
	s.play(anim)
	if life > 0.0:
		fade_out(s, life, 0.25)
	elif not s.sprite_frames.get_animation_loop(anim):
		s.animation_finished.connect(s.queue_free)
	return s

## Giữ life giây rồi mờ dần trong fade giây và tự hủy.
static func fade_out(s: Node3D, life: float, fade := 0.25) -> void:
	var tw := s.create_tween()
	tw.tween_interval(maxf(life - fade, 0.0))
	tw.tween_property(s, "modulate:a", 0.0, fade)
	tw.tween_callback(s.queue_free)

static func duration(base: String, phase: int, anim := &"play") -> float:
	var fr := frames(code(base, phase))
	return Vfx.anim_length(fr, anim) if fr else 0.0
