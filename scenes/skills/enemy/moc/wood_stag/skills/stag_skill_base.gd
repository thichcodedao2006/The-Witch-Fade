class_name WoodStagSkillBase
extends SkillInstance

## Gốc chung cho các chiêu của Mộc Hươu (tự quản lý timeline nhiều nhịp), làm theo QueenSkillBase.
## Hợp đồng với StagAttackState / WoodStag: is_running(), cancel(), skill_finished,
## s.active_boss_skill = self khi đang chạy.
## Lớp con chỉ ghi đè _run(dir, target) (coroutine); sau mỗi await gọi `if not await _wait(t): return`.
## Số liệu: QueenSkillData.params gán vào biến cùng tên của chiêu (tres là nguồn cân bằng).
## Khoảng cách / tốc độ viết theo mét của artifact, đổi ra mét trong game bằng _m().

signal skill_finished

const PROJECTILE := preload("res://scenes/skills/enemy/moc/wood_stag/instances/stag_projectile.tscn")
const SEED_ARC := preload("res://scenes/skills/enemy/moc/wood_stag/instances/stag_seed_arc.tscn")

## Tầm ngực người chơi (m): thân đạn bay ở độ cao này để trúng HurtArea3D của người chơi.
const CHEST := 1.0
## Màu vòng báo nét đứt theo giai đoạn (PAL.mid trong artifact).
const TELE_RING_COLORS := [Color("#D4F55C"), Color("#C24BA0"), Color("#B34BFF")]

var s: WoodStag
var _level := 1
var _running := false
var _cancelled := false
var _spawned: Array[Node] = []
## Âm thanh bám boss của chiêu: _sfx tắt khi chiêu kết thúc / bị hủy; _sfx_timed tự tắt theo life,
## chỉ bị cắt sớm khi chiêu bị hủy.
var _sfx: Array[AudioStreamPlayer3D] = []
var _sfx_timed: Array[AudioStreamPlayer3D] = []
## Bản sao stream đã bật loop (dùng chung, tránh duplicate mỗi lần phát).
static var _loop_streams: Dictionary = {}

func is_running() -> bool:
	return _running

func cancel() -> void:
	_cancelled = true
	_cleanup()
	if is_instance_valid(s):
		s.clear_forced_move()
		if s.active_boss_skill == self:
			s.active_boss_skill = null
	_running = false

func _execute(level: int, dir: Vector3, target: Vector3) -> void:
	s = caster as WoodStag
	if s == null or (s.health and s.health.is_dead):
		return
	_level = level
	_apply_params()
	_running = true
	_cancelled = false
	s.active_boss_skill = self
	await _run(_flat(dir), target)
	if _cancelled or not _running:
		return
	_cleanup()
	if is_instance_valid(s):
		s.clear_forced_move()
		if s.active_boss_skill == self:
			s.active_boss_skill = null
	_running = false
	skill_finished.emit()

func _apply_params() -> void:
	var d := data as QueenSkillData
	if d == null:
		return
	for k in d.params:
		if k in self:
			set(k, d.params[k])
		else:
			push_warning("%s: params có '%s' nhưng chiêu không có biến này" % [d.id, k])

## Lớp con ghi đè.
func _run(_dir: Vector3, _target: Vector3) -> void:
	pass

# =================== Chờ & kiểm tra ===================

func _ok() -> bool:
	return not _cancelled and is_instance_valid(s) and not (s.health and s.health.is_dead)

func _wait(seconds: float) -> bool:
	var left := seconds
	while left > 0.0:
		await get_tree().physics_frame
		if not _ok():
			return false
		left -= get_physics_process_delta_time()
	return _ok()

# =================== Mục tiêu, hướng, tỉ lệ ===================

func _m(arena_m: float) -> float:
	return s.m(arena_m) if is_instance_valid(s) else arena_m

func _phase() -> int:
	return s.phase if is_instance_valid(s) else 0

func _flat(v: Vector3) -> Vector3:
	v.y = 0.0
	return v.normalized() if v.length() > 0.001 else Vector3.ZERO

func _target_node() -> Node3D:
	return s.target if s.has_valid_target() else null

func _target_pos() -> Vector3:
	return s.target.global_position if s.has_valid_target() else s.global_position + s.forward() * 4.0

func _dir_to(p: Vector3, from := Vector3.INF) -> Vector3:
	var o := s.global_position if from == Vector3.INF else from
	var d := _flat(p - o)
	return d if d != Vector3.ZERO else s.forward()

func _flat_dist(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()

## Điểm trên sàn (đấu trường phẳng: cao độ chân boss).
func _ground(p: Vector3) -> Vector3:
	return Vector3(p.x, s.global_position.y, p.z)

func _face(p: Vector3) -> void:
	s.face_direction(_dir_to(p))

func _anim(base: String) -> void:
	s.play_anim(base)
	s.replay_animation()

func _mouth_pos() -> Vector3:
	return s.emit_point(&"mouth")

func _crown_pos() -> Vector3:
	return s.emit_point(&"crown")

## Hướng màn hình của dir có sang trái không (để lật VFX vẽ hướng phải).
func _is_left(dir: Vector3) -> bool:
	var cam := get_viewport().get_camera_3d()
	var right := _flat(cam.global_basis.x) if cam else Vector3.RIGHT
	return dir.dot(right) < 0.0

func _rot(dir: Vector3, angle: float) -> Vector3:
	return dir.rotated(Vector3.UP, angle)

# =================== VFX & vạch báo ===================

func _px(mult := 1.0) -> float:
	return s.vfx_pixel_size * mult

## VFX MH-<base> theo giai đoạn hiện tại tại pos. life > 0: hiệu ứng lặp giữ life giây.
## keep: dọn khi chiêu kết thúc / bị hủy.
func _fx(base: String, pos: Vector3, mult := 1.0, flip := false, life := 0.0, keep := false) -> AnimatedSprite3D:
	var spr := StagFx.spawn(world(), base, _phase(), pos, _px(mult), flip, life)
	if spr and keep:
		_spawned.append(spr)
	return spr

## VFX bắn-rồi-quên lấy từ pool (không trả về sprite → không ai giữ tham chiếu).
func _fx_once(base: String, pos: Vector3, mult := 1.0, flip := false, life := 0.0) -> void:
	StagFx.spawn_pooled(world(), base, _phase(), pos, _px(mult), flip, life)

func _fx_ground_once(base: String, center: Vector3, mult := 1.0, life := 0.0) -> void:
	StagFx.spawn_ground_pooled(world(), base, _phase(), _ground(center), _px(mult), life)

## VFX dán phẳng trên đất (mã ART-*G, vẽ từ trên xuống) tại center (đặt về cao độ sàn).
func _fx_ground(base: String, center: Vector3, mult := 1.0, life := 0.0) -> AnimatedSprite3D:
	return StagFx.spawn_ground(world(), base, _phase(), _ground(center), _px(mult), life)

## VFX lặp bám theo điểm phát (crown / mouth) mỗi frame, sống life giây.
func _fx_follow_point(base: String, kind: StringName, mult: float, life: float) -> AnimatedSprite3D:
	var spr := StagFx.make(base, _phase(), _px(mult))
	if spr == null:
		return null
	world().add_child(spr)
	spr.global_position = s.emit_point(kind)
	spr.play(&"play")
	_spawned.append(spr)
	var follow := func() -> void:
		if not is_instance_valid(spr) or not is_instance_valid(s):
			return
		spr.global_position = s.emit_point(kind)
	get_tree().physics_frame.connect(follow)
	spr.tree_exiting.connect(func() -> void:
		if get_tree() and get_tree().physics_frame.is_connected(follow):
			get_tree().physics_frame.disconnect(follow))
	StagFx.fade_out(spr, life, 0.15)
	return spr

func _marker() -> StagMarker:
	var mk := StagMarker.new()
	world().add_child(mk)
	_spawned.append(mk)
	return mk

func _circle(center: Vector3, radius: float, duration: float) -> StagMarker:
	return _marker().circle(_ground(center), radius, StagMarker.phase_color(_phase()), duration)

## Vòng nét đứt không tô (artifact: vòng báo điểm rơi của hạt ném). color mặc định = màu mid của artifact.
func _ring(center: Vector3, radius: float, duration: float, color := Color(0, 0, 0, 0)) -> StagMarker:
	if color.a <= 0.0:
		color = TELE_RING_COLORS[clampi(_phase(), 0, TELE_RING_COLORS.size() - 1)]
	return _marker().ring(_ground(center), radius, color, duration)

func _line(from: Vector3, dir: Vector3, length: float, width: float, duration: float) -> StagMarker:
	return _marker().line(_ground(from), dir, length, width, StagMarker.phase_color(_phase()), duration)

func _cone(origin: Vector3, dir: Vector3, length: float, half_angle: float, duration: float) -> StagMarker:
	return _marker().cone(_ground(origin), dir, length, half_angle, StagMarker.phase_color(_phase()), duration)

func _shake(amount: float) -> void:
	ScreenFX.shake(amount)

# =================== Đòn đánh ===================

## Nổ AoE tại center (bán kính radius) lên HurtArea3D của người chơi. Trả số mục tiêu trúng.
func _blast(center: Vector3, radius: float, power: float, knockback := 0.0,
		statuses: Array[StatusData] = []) -> int:
	var b := AreaBlast.new()
	b.source = s
	b.skill_id = data.id
	b.element = data.element
	b.power = power
	b.radius = radius
	b.secondary_ratio = 1.0
	b.mask = s.target_hurt_mask
	b.knockback = knockback
	b.knockback_origin = s.global_position
	b.statuses = statuses
	return b.detonate(s, Vector3(center.x, s.global_position.y + CHEST, center.z))

## Áp thẳng một hiệu ứng lên mục tiêu (Ngủ, Ký Sinh…), không gây sát thương.
func _apply_status(target: Node, st: StatusData) -> void:
	if st == null or target == null or not is_instance_valid(target):
		return
	var comp := target.get_node_or_null(^"StatusComponent") as StatusComponent
	if comp:
		comp.apply(st, s)

## Bắn 1 viên đạn MH-<base> từ điểm phát kind, bay theo dir (mặt phẳng ngang).
## speed, range_m tính theo mét của artifact (đã đổi qua _m()).
func _shoot(base: String, kind: StringName, dir: Vector3, speed: float, range_m: float, power: float,
		mult := 1.0, pierce := false, statuses: Array[StatusData] = [], from := Vector3.INF) -> StagProjectile:
	var origin := s.emit_point(kind) if from == Vector3.INF else from
	var body_pos := Vector3(origin.x, s.global_position.y + CHEST, origin.z)
	# Lấy từ kho PoolManager (đã nằm trong World tại body_pos); cấu hình xong mới launch().
	var p := PoolManager.acquire(PROJECTILE, world(), body_pos) as StagProjectile
	if p == null:
		return null
	p.direction = dir
	p.speed = _m(speed)
	p.max_distance = _m(range_m)
	p.power = power
	p.element = data.element
	p.knockback_force = data.get_knockback(_level)
	p.source = s
	p.skill_id = data.id
	p.collision_mask = s.target_hurt_mask
	p.can_trigger_reaction = false
	p.pierce = pierce
	p.statuses_on_hit = statuses
	p.lift = maxf(origin.y - body_pos.y, 0.0) if from == Vector3.INF else 0.0
	p.setup_visual(base, _phase(), _px(mult))
	p.launch()
	return p

## Ném 1 hạt MH-SEED theo vòng cung từ đỉnh đầu tới to (mặt đất), bay đúng t giây. Trả ThrowArc.
func _lob(to: Vector3, t: float, mult := 1.0) -> ThrowArc:
	var arc := SEED_ARC.instantiate() as ThrowArc
	arc.min_flight_time = t
	arc.max_flight_time = t
	var body := arc.body as AnimatedSprite3D
	if body:
		var c := StagFx.code("ART-SEED", _phase())   # hạt nâu vẽ lại từ mh_vfx.js (artifact)
		body.sprite_frames = StagFx.frames(c)
		body.offset = StagFx.offset(c)
		body.pixel_size = _px(mult)
		body.play(&"play")
	var from := _crown_pos()
	AudioManager.play_at(&"stag_throw_seed", from)
	add_to_world(arc, from)
	arc.launch(from, _ground(to))
	if body:
		StagSeedTrail.follow(world(), body, _phase(), s.vfx_pixel_size)   # vệt bay như MHV.trail
	return arc

# =================== Âm thanh ===================

## Phát cue id (SoundLibrary) bám theo boss. loop: lặp tới khi _sfx_stop / chiêu kết thúc.
## life > 0: tự nhỏ dần rồi tắt sau life giây (vd. bằng thời gian sống của lốc lá).
func _sfx_follow(id: StringName, loop := false, life := -1.0, fade := 0.3) -> AudioStreamPlayer3D:
	if not is_instance_valid(s):
		return null
	var p := AudioManager.play_at(id, s.global_position)
	if p == null:
		return null
	p.set_meta(&"follow", s)
	if loop:
		var st := _looping(p.stream)
		if st != p.stream:
			var pos := p.get_playback_position()
			p.stream = st
			p.play(pos)
	p.set_meta(&"stag_t", p.get_meta(&"t", 0))
	if life > 0.0:
		_fade_stop(p, fade, maxf(life - fade, 0.0))
		_sfx_timed.append(p)
	else:
		_sfx.append(p)
	return p

## Như _sfx_follow nhưng bám một node khác (lốc, khối bay…), không gắn với chiêu: node bị xóa thì tiếng tắt.
## life > 0: tự nhỏ dần trong fade giây cuối.
func _sfx_follow_node(id: StringName, node: Node3D, loop := false, life := -1.0, fade := 0.3) -> AudioStreamPlayer3D:
	if node == null or not is_instance_valid(node):
		return null
	var p := AudioManager.play_at(id, node.global_position)
	if p == null:
		return null
	p.set_meta(&"follow", node)
	if loop:
		var st := _looping(p.stream)
		if st != p.stream:
			var pos := p.get_playback_position()
			p.stream = st
			p.play(pos)
	p.set_meta(&"stag_t", p.get_meta(&"t", 0))
	if life > 0.0:
		_fade_stop(p, fade, maxf(life - fade, 0.0))
	return p

## Tắt nhỏ dần một tiếng do _sfx_follow phát.
func _sfx_stop(p: AudioStreamPlayer3D, fade := 0.2) -> void:
	_sfx.erase(p)
	_sfx_timed.erase(p)
	_fade_stop(p, fade)

## Nhỏ dần rồi dừng (sau delay giây). Player đã bị AudioManager tái dùng cho tiếng khác thì bỏ qua.
static func _fade_stop(p: AudioStreamPlayer3D, fade: float, delay := 0.0) -> void:
	if p == null or not is_instance_valid(p) or not p.playing:
		return
	if int(p.get_meta(&"t", 0)) != int(p.get_meta(&"stag_t", -1)):
		return
	var old: Variant = p.get_meta(&"fade") if p.has_meta(&"fade") else null
	if old is Tween and (old as Tween).is_valid():
		(old as Tween).kill()
	var tw := p.create_tween()
	if delay > 0.0:
		tw.tween_interval(delay)
	tw.tween_property(p, "volume_db", -80.0, maxf(fade, 0.01))
	tw.tween_callback(p.stop)
	p.set_meta(&"fade", tw)      # AudioManager tái dùng player thì tự hủy tween này

static func _looping(st: AudioStream) -> AudioStream:
	if st == null:
		return st
	if _loop_streams.has(st):
		return _loop_streams[st]
	var dup := st.duplicate()
	if dup is AudioStreamMP3:
		(dup as AudioStreamMP3).loop = true
	elif dup is AudioStreamOggVorbis:
		(dup as AudioStreamOggVorbis).loop = true
	elif dup is AudioStreamWAV:
		(dup as AudioStreamWAV).loop_mode = AudioStreamWAV.LOOP_FORWARD
	else:
		return st
	_loop_streams[st] = dup
	return dup

func _cleanup() -> void:
	for p in _sfx:
		_fade_stop(p, 0.2)
	_sfx.clear()
	if _cancelled:
		for p in _sfx_timed:
			_fade_stop(p, 0.2)
	_sfx_timed.clear()
	for n in _spawned:
		if is_instance_valid(n) and not n.is_queued_for_deletion():
			# Vạch báo / VFX tự hủy theo thời gian; chỉ dọn ngay khi chiêu bị hủy.
			if not _cancelled and (n is StagMarker):
				continue
			n.queue_free()
	_spawned.clear()
