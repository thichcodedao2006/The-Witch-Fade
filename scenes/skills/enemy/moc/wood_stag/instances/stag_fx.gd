class_name StagFx
extends RefCounted

## Tra và phát VFX MH-* của Mộc Hươu (assets/monsters/moc/wood_stag/vfx_mh/).
## Mã gốc (vd. "SLASH-B") + giai đoạn → biến thể _p1/_p2/_p3; thiếu biến thể của giai đoạn
## đang đánh thì lấy giai đoạn gần nhất. Mọi SpriteFrames có animation "play" (WALL thêm rise/hold/retract).
## offset của sprite đưa điểm neo của hiệu ứng về gốc node (vfx_mh.json).

const DIR := "res://assets/monsters/moc/wood_stag/vfx_mh/"

static var _meta: Dictionary = {}
static var _frames: Dictionary = {}
## Mã VFX đang nạp nền (mã → đường dẫn), xem preload_phase().
static var _pending: Dictionary = {}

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
		if _pending.has(c):
			# Đã nạp nền xong thì lấy ngay; chưa xong thì chỉ chờ phần còn lại.
			_frames[c] = ResourceLoader.load_threaded_get(_pending[c])
			_pending.erase(c)
		else:
			_frames[c] = load(DIR + "MH-%s_frames.tres" % c)
	return _frames[c]

## Nạp nền (thread) SpriteFrames của 1 giai đoạn (0 = GĐ1 … 2 = GĐ3) cùng các mã không có hậu tố _pN.
## Atlas VFX rất lớn (tới ~3000×4700, Lossless) → load() đồng bộ lúc chiêu dùng lần đầu làm khựng khung hình.
## Không nạp cả 3 GĐ một lúc: atlas không nén chiếm nhiều VRAM.
static func preload_phase(phase: int) -> void:
	if phase < 0 or phase > 2:
		return
	_load_meta()
	var suffix := "_p%d" % (phase + 1)
	for key in _meta.keys():
		var c := String(key)
		var phased := c.length() > 3 and c.substr(c.length() - 3, 2) == "_p" and c.right(1).is_valid_int()
		if phased and not c.ends_with(suffix):
			continue
		if _frames.has(c) or _pending.has(c):
			continue
		var path := DIR + "MH-%s_frames.tres" % c
		if not ResourceLoader.exists(path):
			continue
		if ResourceLoader.load_threaded_request(path) == OK:
			_pending[c] = path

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

# =================== Pool (PoolManager) ===================
## spawn_pooled / spawn_ground_pooled: như spawn / spawn_ground nhưng sprite lấy từ kho và tự trả về kho
## khi hết anim (hoặc hết life). QUY TẮC: chỉ chỉnh thuộc tính ngay sau khi gọi (cùng frame); KHÔNG giữ
## sprite qua await, KHÔNG queue_free, KHÔNG connect signal / tween riêng. Cần giữ lâu hơn (vd. rễ gai
## đứng chờ báo) thì lưu token(s), kiểm tra is_live(s, tok) trước mỗi lần đụng tới, hủy sớm bằng release(s, tok).
const POOL_KEY := "stagfx#sprite"
## Frenzy Thorn có tới ~216 gai cùng lúc → giữ lại nhiều hơn mặc định 32 của PoolManager.
const POOL_LIMIT := 160
const META_GEN := &"_stagfx_gen"
const META_END := &"_stagfx_end"
const META_TW := &"_stagfx_tw"
static var _pool_limit_set := false

static func spawn_pooled(parent: Node, base: String, phase: int, pos: Vector3, px: float,
		flip := false, life := 0.0, anim := &"play") -> AnimatedSprite3D:
	var s := _acquire_pooled(parent, base, phase, pos, px, anim, true)
	if s == null:
		return null
	s.flip_h = flip
	_start_pooled(s, life, anim)
	return s

static func spawn_ground_pooled(parent: Node, base: String, phase: int, pos: Vector3, px: float,
		life := 0.0, anim := &"play") -> AnimatedSprite3D:
	var s := _acquire_pooled(parent, base, phase, pos + Vector3.UP * 0.03, px, anim, false)
	if s == null:
		return null
	s.sorting_offset = 0.0
	s.global_basis = Basis(Vector3.RIGHT, -PI * 0.5)
	_start_pooled(s, life, anim)
	return s

## Thế hệ hiện tại của sprite pooled (-1 nếu không hợp lệ). Mỗi lần lấy ra từ kho tăng 1.
static func token(s) -> int:
	if s == null or not is_instance_valid(s):
		return -1
	return int(s.get_meta(META_GEN, -1))

## Sprite vẫn đang dùng cho đúng lượt có token tok (chưa về kho, chưa bị chỗ khác lấy lại).
static func is_live(s, tok: int) -> bool:
	return tok >= 0 and s != null and is_instance_valid(s) and int(s.get_meta(META_GEN, -1)) == tok \
		and bool(s.get_meta(PoolManager.META_ACTIVE, false))

## Trả sớm về kho (vd. chiêu bị hủy). Sai token = sprite đã thuộc lượt khác → bỏ qua.
static func release(s, tok: int) -> void:
	if not is_live(s, tok):
		return
	var tw: Variant = s.get_meta(META_TW, null)
	if tw is Tween and (tw as Tween).is_valid():
		(tw as Tween).kill()
	s.remove_meta(META_TW)
	var end: Variant = s.get_meta(META_END, null)
	if end is Callable and s.animation_finished.is_connected(end):
		s.animation_finished.disconnect(end)
	s.remove_meta(META_END)
	(s as AnimatedSprite3D).stop()
	PoolManager.release(s)

static func _acquire_pooled(parent: Node, base: String, phase: int, pos: Vector3, px: float,
		anim: StringName, billboard: bool) -> AnimatedSprite3D:
	if parent == null:
		return null
	var c := code(base, phase)
	var fr := frames(c)
	if fr == null or not fr.has_animation(anim):
		return null
	if not _pool_limit_set:
		_pool_limit_set = true
		PoolManager.set_limit(POOL_KEY, POOL_LIMIT)
	var create := func() -> Node:
		return AnimatedSprite3D.new()
	var s := PoolManager.acquire_custom(POOL_KEY, create, parent, pos) as AnimatedSprite3D
	if s == null:
		return null
	# Đặt lại mọi thuộc tính (giống make() / Vfx.make_sprite) — sprite có thể vừa được chiêu khác chỉnh.
	s.sprite_frames = fr
	s.animation = anim
	s.pixel_size = px
	s.offset = offset(c)
	s.centered = true
	s.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	s.alpha_cut = SpriteBase3D.ALPHA_CUT_DISABLED
	s.shaded = false
	s.double_sided = true
	s.billboard = BaseMaterial3D.BILLBOARD_ENABLED if billboard else BaseMaterial3D.BILLBOARD_DISABLED
	s.sorting_offset = 1.0
	s.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	s.no_depth_test = false
	s.render_priority = 0
	s.flip_h = false
	s.flip_v = false
	s.modulate = Color.WHITE
	s.speed_scale = 1.0
	s.frame = 0
	s.frame_progress = 0.0
	s.global_basis = Basis.IDENTITY
	s.set_meta(META_GEN, int(s.get_meta(META_GEN, 0)) + 1)
	return s

static func _start_pooled(s: AnimatedSprite3D, life: float, anim: StringName) -> void:
	var tok := token(s)
	s.play(anim)
	if life > 0.0:
		var tw := s.create_tween()
		tw.tween_interval(maxf(life - 0.25, 0.0))
		tw.tween_property(s, "modulate:a", 0.0, 0.25)
		tw.tween_callback(func() -> void: release(s, tok))
		s.set_meta(META_TW, tw)
	elif not s.sprite_frames.get_animation_loop(anim):
		var end := func() -> void: release(s, tok)
		s.animation_finished.connect(end, CONNECT_ONE_SHOT)
		s.set_meta(META_END, end)
	# anim lặp + life = 0: giữ tới khi người gọi release (như spawn() gốc giữ tới khi bị free).

## Giữ life giây rồi mờ dần trong fade giây và tự hủy.
static func fade_out(s: Node3D, life: float, fade := 0.25) -> void:
	var tw := s.create_tween()
	tw.tween_interval(maxf(life - fade, 0.0))
	tw.tween_property(s, "modulate:a", 0.0, fade)
	tw.tween_callback(s.queue_free)

static func duration(base: String, phase: int, anim := &"play") -> float:
	var fr := frames(code(base, phase))
	return Vfx.anim_length(fr, anim) if fr else 0.0
