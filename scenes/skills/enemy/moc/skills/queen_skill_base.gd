class_name QueenSkillBase
extends SkillInstance

## Gốc chung cho các chiêu của Ong chúa v2.3 (tự quản lý timeline nhiều nhịp).
## Hợp đồng với QueenAttackState / QueenBee: is_running(), cancel(), skill_finished,
## q.active_boss_skill = self khi đang chạy.
## Lớp con chỉ ghi đè _run(dir, target) (coroutine); sau mỗi await gọi `if not await _wait(t): return`.

signal skill_finished

const COL_HONEY := Color(0.96, 0.70, 0.0, 0.9)
const COL_POISON := Color(0.65, 0.3, 1.0, 0.9)
const COL_RED := Color(1.0, 0.16, 0.16, 0.9)
const COL_ORANGE := Color(1.0, 0.48, 0.24, 0.9)
const COL_WHITE := Color(1.0, 0.95, 0.84, 0.6)
const COL_GREEN := Color(0.48, 0.85, 0.56, 0.9)

## Rung / giật màn / hitstop theo 3 tầng va chạm (Nhẹ / Vừa / Mạnh) của spec (đơn vị ScreenFX.shake).
const TIER_SHAKE := [0.0, 3.0, 6.0, 11.0]
const TIER_KICK := [0.0, 1.5, 4.0, 8.0]
const TIER_HITSTOP := [0.0, 0.04, 0.07, 0.11]

@export var marker_scene: PackedScene
## QBEE-02 (charge, splash…) / QBEE-04 (burst): VFX sprite có sẵn của Ong chúa.
@export var vfx_frames: SpriteFrames
@export var vfx_pixel_size := 0.03125
## Độ cao tham chiếu cho hình bám thân boss (sao kiệt sức, tụ sáng trên cao…). Điểm bắn gai lấy theo STING.
@export var sting_height := 1.0

## Điểm phát trên sprite boss (spec "Điểm phát"): [dx, h] px trên frame 224×224, chân ở y = 198.
## Đổi ra mét theo pixel_size của sprite boss; cộng độ bay hiện tại (gốc boss đã ở độ cao bay).
const STING := {&"down": Vector2(-1, 4), &"down_right": Vector2(-1, 4), &"right": Vector2(1, 4),
	&"up_right": Vector2(0, 3), &"up": Vector2(0, 3), &"up_left": Vector2(0, 3), &"left": Vector2(0, 4),
	&"down_left": Vector2(-2, 4)}
const MOUTH := {&"down": Vector2(0, 112), &"down_right": Vector2(6, 112), &"right": Vector2(14, 114),
	&"up_right": Vector2(10, 118), &"up": Vector2(0, 123), &"up_left": Vector2(-10, 118),
	&"left": Vector2(-14, 114), &"down_left": Vector2(-6, 113)}

var q: QueenBee
var _level := 1
var _running := false
var _cancelled := false
var _spawned: Array[Node] = []

func is_running() -> bool:
	return _running

func cancel() -> void:
	_cancelled = true
	_cleanup()
	if is_instance_valid(q):
		q.clear_forced_move()
		if q.health == null or not q.health.is_dead:
			q.set_contact_hit_enabled(true)
		if q.active_boss_skill == self:
			q.active_boss_skill = null
	_running = false

func _execute(level: int, dir: Vector3, target: Vector3) -> void:
	q = caster as QueenBee
	if q == null or (q.health and q.health.is_dead):
		return
	_level = level
	_apply_params()
	_running = true
	_cancelled = false
	q.active_boss_skill = self
	await _run(_flat(dir), target)
	if _cancelled or not _running:
		return
	_cleanup()
	if is_instance_valid(q):
		q.clear_forced_move()
		q.set_contact_hit_enabled(true)
		if q.active_boss_skill == self:
			q.active_boss_skill = null
	_running = false
	skill_finished.emit()

## Gán QueenSkillData.params vào biến của chiêu (sai tên thì cảnh báo).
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
	return not _cancelled and is_instance_valid(q) and not (q.health and q.health.is_dead)

## Chờ seconds giây vật lý. false: chiêu đã bị hủy / boss chết → lớp con return ngay.
func _wait(seconds: float) -> bool:
	var left := seconds
	while left > 0.0:
		await get_tree().physics_frame
		if not _ok():
			return false
		left -= get_physics_process_delta_time()
	return _ok()

# =================== Mục tiêu & hướng ===================

func _flat(v: Vector3) -> Vector3:
	v.y = 0.0
	return v.normalized() if v.length() > 0.001 else Vector3.ZERO

func _target_pos() -> Vector3:
	return q.target.global_position if q.has_valid_target() else q.global_position + q.forward() * 4.0

## Vận tốc ngang của người chơi (m/s) để đón đầu.
func _target_vel() -> Vector3:
	var body: CharacterBody3D = q.target as CharacterBody3D if q.has_valid_target() else null
	return Vector3(body.velocity.x, 0.0, body.velocity.z) if body else Vector3.ZERO

## Vị trí người chơi sau t giây nếu giữ nguyên hướng chạy.
func _lead(t: float) -> Vector3:
	return _target_pos() + _target_vel() * t

func _dir_to(p: Vector3, from := Vector3.INF) -> Vector3:
	var o := q.global_position if from == Vector3.INF else from
	var d := _flat(p - o)
	return d if d != Vector3.ZERO else q.forward()

## Hướng trên mặt đất → hướng trên màn hình (x sang phải, y xuống dưới), cho ScreenFX.kick.
func _screen_dir(dir: Vector3) -> Vector2:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return Vector2.ZERO
	var right := _flat(cam.global_basis.x).normalized()
	var away := _flat(-cam.global_basis.z).normalized()
	return Vector2(dir.dot(right), -dir.dot(away)).normalized()

func _face(p: Vector3) -> void:
	q.face_direction(_dir_to(p))

func _anim(base: String) -> void:
	q.play_anim(base)
	q.replay_animation()

func _sting_pos() -> Vector3:
	return q.global_position + _emit_offset(STING)

func _mouth_pos() -> Vector3:
	return q.global_position + _emit_offset(MOUTH)

## Offset điểm phát theo hướng boss đang quay: dx theo trục ngang màn hình, h theo trục đứng.
func _emit_offset(table: Dictionary) -> Vector3:
	var px: Vector2 = table.get(StringName(q.direction), table[&"down"])
	var ps := q.sprite.pixel_size if q.sprite else 0.03125
	var right := Vector3.RIGHT
	var cam := get_viewport().get_camera_3d()
	if cam:
		right = _flat(cam.global_basis.x)
	return right * px.x * ps + Vector3.UP * px.y * ps

## Mặt đất ở vị trí của người chơi (boss bay nên không lấy y của boss).
func _ground_y() -> float:
	return q.target.global_position.y if q.has_valid_target() else q.global_position.y - q.hover_height

## Mặt sàn ngay dưới p (tổ ong 2 tầng: chân boss và người chơi có thể ở 2 tầng khác nhau).
## Bắn tia từ trên tầng cao hơn giữa p / boss xuống; không trúng gì thì lấy sàn của người chơi.
func _on_ground(p: Vector3) -> Vector3:
	var top := maxf(p.y, q.global_position.y) + q.level_height + 0.5
	var mask := q.down_ray.collision_mask if q.down_ray else 1
	var query := PhysicsRayQueryParameters3D.create(Vector3(p.x, top, p.z), Vector3(p.x, p.y - 8.0, p.z), mask)
	var hit := q.get_world_3d().direct_space_state.intersect_ray(query)
	return Vector3(p.x, hit.position.y if hit else _ground_y(), p.z)

## Hướng dir xoay quanh trục Y một góc (radian).
func _rot(dir: Vector3, angle: float) -> Vector3:
	return dir.rotated(Vector3.UP, angle)

## Các hướng của một quạt n tia, tổng góc deg, quanh base.
func _fan(base: Vector3, n: int, deg: float, offset_deg := 0.0) -> Array[Vector3]:
	var out: Array[Vector3] = []
	for i in n:
		var a := offset_deg if n == 1 else -deg * 0.5 + deg * i / float(n - 1) + offset_deg
		out.append(_rot(base, deg_to_rad(a)))
	return out

# =================== Di chuyển ===================

## Bay thẳng tới p (mặt phẳng ngang). Dừng khi tới nơi, đụng tường hoặc hết max_time.
func _fly_to(p: Vector3, speed: float, max_time := 3.0) -> bool:
	var t := 0.0
	while t < max_time:
		var to := p - q.global_position
		to.y = 0.0
		if to.length() < 0.4:
			break
		var step := to.normalized() * minf(speed, to.length() / maxf(get_physics_process_delta_time(), 0.001))
		q.set_forced_move(Vector2(step.x, step.z))
		q.face_direction(to.normalized())
		await get_tree().physics_frame
		if not _ok():
			return false
		t += get_physics_process_delta_time()
		if t > 0.1 and q.is_on_wall():
			break
	q.clear_forced_move()
	return true

## Lao thẳng dir dài length bằng DashHitArea3D (tắt hitbox chạm thân). Trúng người chơi: tầng hit_tier.
## on_step(pos) gọi mỗi step_m mét đường đi (vệt cháy / vệt độc). false: chiêu bị hủy.
func _dash(dir: Vector3, length: float, speed: float, power: float, hit_tier := 3,
		on_step := Callable(), step_m := 1.0) -> bool:
	q.set_contact_hit_enabled(false)
	_setup_dash_hitbox(power)
	q.face_direction(dir)
	_anim("dash")
	var travelled := 0.0
	var step_d := 0.0
	var hit := false
	var prev := q.global_position
	while travelled < length:
		q.set_forced_move(Vector2(dir.x, dir.z) * speed)
		if not hit and q.dash_hit_area and q.dash_hit_area.hit_once() > 0:
			hit = true
			_juice(hit_tier)
			_star(_target_pos() + Vector3.UP, 1.6 if hit_tier >= 3 else 1.0)
		await get_tree().physics_frame
		if not _ok():
			return false
		var step := q.global_position - prev
		step.y = 0.0
		prev = q.global_position
		travelled += step.length()
		step_d += step.length()
		if step_d >= step_m:
			step_d = 0.0
			if on_step.is_valid():
				on_step.call(q.global_position)
		if step.length() < 0.01 and q.is_on_wall():
			break
	q.clear_forced_move()
	q.set_contact_hit_enabled(true)
	return true

func _setup_dash_hitbox(power: float) -> void:
	var area := q.dash_hit_area
	if area == null:
		push_warning("%s: không tìm thấy Direction/DashHitArea3D" % data.id)
		return
	area.auto_hit_on_enter = false
	area.collision_layer = 0
	area.collision_mask = q.target_hurt_mask
	area.power = power
	area.element = data.element
	area.knockback_force = data.get_knockback(_level)
	area.knockup_force = data.get_knockup(_level)
	area.source = q
	area.skill_id = data.id

# =================== Đạn ===================

## Bắn 1 viên Projectile3D (gai) từ STING theo dir.
func _fire(scene: PackedScene, dir: Vector3, speed: float, power: float, range_m: float,
		size := 1.0) -> Projectile3D:
	if scene == null:
		return null
	var p := scene.instantiate() as Projectile3D
	if p == null:
		push_warning("%s: scene gai không phải Projectile3D" % data.id)
		return null
	p.direction = dir
	p.speed = speed
	p.max_distance = range_m
	p.power = power
	p.element = data.element
	p.knockback_force = data.get_knockback(_level)
	p.source = q
	p.skill_id = data.id
	p.collision_mask = q.target_hurt_mask
	p.can_trigger_reaction = false
	if size != 1.0:
		p.scale = Vector3.ONE * size
		if p.visual:
			p.visual.scale = Vector3.ONE * size
	var spr := spike_sprite(p)
	if spr and size >= 1.3 and spr.animation == &"spr_spike_poison":
		# Gai to có sprite riêng (40×16) → không phóng thêm hình.
		spr.play(&"spr_spike_poison_big")
		spr.offset = QueenFx.OFFSETS[&"spr_spike_poison_big"]
		if p.visual:
			p.visual.scale = Vector3.ONE
	if p is QueenSpike and spr:
		(p as QueenSpike).set_trail_points(10 if spr.animation == &"spr_spike_poison_big" else 7)
	add_to_world(p, _sting_pos())
	AudioManager.play_at(&"queen_energy_bullet", _sting_pos())
	var kind := &"honey" if spr and spr.animation == &"spr_spike_honey" else &"poison"
	QueenFx.muzzle(world(), _sting_pos() + dir * 0.4, dir, kind, size)
	# Quầng tại STING r 22 px, a 0,9.
	QueenFx.glow(world(), &"p_glow_soft", _sting_pos(), 0.15, 22.0 / 32.0 * size,
		Color(1.0, 0.75, 0.2, 0.9) if kind == &"honey" else Color(0.7, 0.35, 1.0, 0.9))
	QueenFx.recoil(q.sprite, dir, 7.0)
	_shake(1.6)
	_spike_stuck_on_expire(p, kind)
	return p

## Gai bay hết tầm / chạm tường (không trúng người chơi): cắm nghiêng xuống đất, tan dần + vòng sóng nhỏ.
func _spike_stuck_on_expire(p: Projectile3D, kind: StringName) -> void:
	var hit := [false]
	p.hitted.connect(func(_a: Area3D) -> void: hit[0] = true)
	var parent := world()
	var gy := _ground_y()
	var spr := spike_sprite(p)
	var big := spr != null and spr.animation != &"spr_spike_honey" and spr.animation != &"spr_spike_poison"
	p.tree_exiting.connect(func() -> void:
		if (hit[0] and not p.pierce) or not is_instance_valid(parent) or not parent.is_inside_tree():
			return
		var pos := Vector3(p.global_position.x, gy, p.global_position.z)
		# Đang trong lúc gỡ node khỏi cây → thêm node mới ở frame sau.
		_defer_stuck(parent, pos, p.direction, kind, big), CONNECT_ONE_SHOT)

## Lambda tạo trong hàm static (không giữ skill, skill có thể đã bị free) chạy ở frame sau.
static func _defer_stuck(parent: Node, pos: Vector3, dir: Vector3, kind: StringName, big: bool) -> void:
	parent.get_tree().process_frame.connect(func() -> void:
		_spawn_stuck(parent, pos, dir, kind, big), CONNECT_ONE_SHOT)

static func _spawn_stuck(parent: Node, pos: Vector3, dir: Vector3, kind: StringName, big: bool) -> void:
	if not is_instance_valid(parent) or not parent.is_inside_tree():
		return
	var s := QueenFx.make(StringName("fx_spike_stuck_" + str(kind)))
	parent.add_child(s)
	s.global_position = pos
	s.scale = Vector3.ONE * (1.8 if big else 1.4)
	var cam := s.get_viewport().get_camera_3d()
	if cam and dir.dot(cam.global_basis.x) < 0.0:
		s.flip_h = true
	var tw := s.create_tween()
	tw.tween_interval(0.12)
	tw.tween_callback(s.play.bind(s.animation))
	tw.tween_property(s, "modulate:a", 0.0, 0.7 if big else 0.48)
	tw.tween_callback(s.queue_free)
	ScreenFX.shake(3.0 if big else 1.4)
	# Spec "hết tầm": vòng sóng r 20 px, 5 tia, 4 mảnh (gai độc: mảnh độc + vết độc nhỏ bốc bọt).
	var col := Color(1.0, 0.8, 0.3) if kind == &"honey" else Color(0.75, 0.45, 1.0)
	QueenFx.shockwave(parent, pos, 20.0 * QueenFx.PX, kind)
	QueenFx.burst(parent, &"p_spark_streak", pos + Vector3.UP * 0.2, 5, 4.0, 0.25, 0.0, 1.0, col, 80.0)
	QueenFx.burst(parent, StringName("p_shard_" + ("chitin" if kind == &"honey" else "poison")),
		pos + Vector3.UP * 0.2, 4, 2.5, 0.8, -18.0, 1.1, Color.WHITE, 70.0)
	if kind == &"poison":
		QueenFx.ground(parent, &"fx_poison_wake", pos, 0.5)
		QueenFx.burst(parent, &"p_droplet_poison", pos + Vector3.UP * 0.2, 5, 3.0, 0.5, -14.0, 1.5)

## AnimatedSprite3D của gai (Visual/Sprite), null nếu scene gai không có.
static func spike_sprite(p: Projectile3D) -> AnimatedSprite3D:
	return p.visual.get_node_or_null(^"Sprite") as AnimatedSprite3D if p and p.visual else null

# =================== Vạch báo & VFX ===================

func _marker() -> QueenGroundMarker:
	if marker_scene == null:
		return null
	var m := marker_scene.instantiate() as QueenGroundMarker
	world().add_child(m)
	_spawned.append(m)
	return m

## Vòng báo trên đất. Không bị dọn khi chiêu kết thúc (đạn/bom đang bay vẫn cần), chỉ khi bị hủy.
func _circle(center: Vector3, radius: float, color: Color, duration: float,
		fill := true, arc_drain := false) -> QueenGroundMarker:
	var m := _marker()
	if m:
		m.circle(_on_ground(center), radius, color, duration, fill, arc_drain)
	return m

func _line(from: Vector3, dir: Vector3, length: float, width: float, color: Color,
		duration: float) -> QueenGroundMarker:
	var m := _marker()
	if m:
		m.line(_on_ground(from), dir, length, width, color, duration)
	return m

## Vạch báo hướng bắn (VFX_Fan_Warn): dải mảnh dài length từ chân boss.
func _fan_warn(dirs: Array[Vector3], color: Color, duration: float, length := 9.5) -> void:
	for d in dirs:
		_line(q.global_position + d * 0.6, d, length, 0.22, color, duration)

## Tụ sáng artifact (fx_charge_glow_<kind>) bám boss, kéo dài đúng duration; dọn khi chiêu xong / hủy.
func _charge(height: float, kind: StringName, duration: float, size := 1.0) -> AnimatedSprite3D:
	var s := QueenFx.charge(q, height, kind, duration, size)
	if s:
		_spawned.append(s)
	return s

## Hình trên đất (artifact) tại pos, bán kính radius (0 = gốc), sống life giây (0 = hết anim).
func _ground_fx(anim: StringName, pos: Vector3, radius := 0.0, life := 0.0, fade := 0.3) -> AnimatedSprite3D:
	return QueenFx.ground(world(), anim, _on_ground(pos), radius, life, fade)

## Sóng vòng màu kind nở tới radius tại pos (mặt đất).
func _shock(pos: Vector3, radius: float, kind: StringName) -> void:
	QueenFx.shockwave(world(), _on_ground(pos), radius, kind)

## Kiệt sức: 3 sao xoay trên đầu boss trong duration giây.
func _exhausted(duration: float) -> void:
	var s := QueenFx.make(&"fx_exhausted_stars")
	q.add_child(s)
	s.position = Vector3.UP * (sting_height + 2.2)
	s.scale = Vector3.ONE * 1.5
	s.play(&"fx_exhausted_stars")
	QueenFx.fade_out(s, duration, 0.3)
	_spawned.append(s)
	# Thở phì khói từ đầu mỗi 0,45 s.
	var puff := QueenFx.burst(q, &"p_smoke_puff", q.global_position + Vector3.UP * (sting_height + 1.8),
		maxi(int(duration / 0.45), 1), 1.2, 0.9, 0.6, 1.8, Color(1, 1, 1, 0.7), 40.0, Vector3.UP, true, 2.0, duration)
	if puff:
		puff.local_coords = true
		puff.position = Vector3.UP * (sting_height + 1.8)
		puff.explosiveness = 0.0

## Sao trắng tại điểm chạm (tầng Mạnh ×1,6).
func _star(pos: Vector3, size := 1.0) -> void:
	QueenFx.once(world(), &"fx_impact_star", pos, size * 1.5)
	QueenFx.glow(world(), &"p_glow_soft", pos, 0.2, size * 1.2, Color(1, 0.95, 0.8))
	QueenFx.burst(world(), &"p_ember", pos, int(6 * size), 6.0 * size, 0.35, -6.0, 1.5, Color.WHITE, 180.0)

## Phát 1 animation VFX tại pos rồi tự hủy (frames mặc định = vfx_frames).
func _vfx_once(anim: StringName, pos: Vector3, frames: SpriteFrames = null, size := 1.0) -> AnimatedSprite3D:
	var f := frames if frames else vfx_frames
	if f == null or not f.has_animation(anim):
		return null
	var s := Vfx.spawn_once(world(), f, anim, pos, vfx_pixel_size * size, Vector2.ZERO, true)
	s.alpha_cut = SpriteBase3D.ALPHA_CUT_DISABLED
	s.sorting_offset = 1.0
	return s

## VFX lặp, bám theo boss (offset theo độ cao), dọn khi chiêu xong / bị hủy.
func _vfx_follow(anim: StringName, height: float, frames: SpriteFrames = null, size := 1.0) -> AnimatedSprite3D:
	var f := frames if frames else vfx_frames
	if f == null or not f.has_animation(anim):
		return null
	var s := Vfx.make_sprite(f, anim, vfx_pixel_size * size, Vector2.ZERO, true)
	s.alpha_cut = SpriteBase3D.ALPHA_CUT_DISABLED
	s.sorting_offset = 1.0
	s.position = Vector3.UP * height
	q.add_child(s)
	s.play(anim)
	_spawned.append(s)
	return s

func _shake(amount: float) -> void:
	ScreenFX.shake(amount)

## Rung tăng dần trong lúc gồng (chargeGlow shake của artifact): amount × 0,5 → amount × 1,5.
func _charge_rumble(amount: float, duration: float) -> void:
	create_tween().tween_method(func(k: float) -> void: ScreenFX.rumble(amount * (0.5 + k)),
		0.0, 1.0, duration)

## Tầng va chạm 1/2/3: rung + hitstop (+ chớp màn hình ở tầng Mạnh).
func _juice(tier: int) -> void:
	tier = clampi(tier, 1, 3)
	_shake(TIER_SHAKE[tier])
	ScreenFX.kick(Vector2.DOWN, TIER_KICK[tier])
	ScreenFX.hitstop(TIER_HITSTOP[tier])
	if tier == 3:
		ScreenFX.flash(0.1, 0.25)

## Nổ AoE tại center (không dùng hitbox scene). Trả số mục tiêu trúng.
## fx_kind khác rỗng: kèm sóng vòng fx_shockwave_<fx_kind>; trúng người chơi thì thêm sao chạm.
func _blast(center: Vector3, radius: float, power: float, knockback := 0.0,
		statuses: Array[StatusData] = [], fx_kind: StringName = &"") -> int:
	if fx_kind != &"":
		_shock(center, radius, fx_kind)
		var shard: StringName = {&"poison": &"poison", &"honey": &"honey", &"orange": &"honey", &"red": &"chitin"}.get(fx_kind, &"")
		if shard != &"":
			QueenFx.debris(world(), _on_ground(center), shard, clampi(int(radius * 3.0), 3, 14), 3.0 + radius)
	var b := AreaBlast.new()
	b.source = q
	b.skill_id = data.id
	b.element = data.element
	b.power = power
	b.radius = radius
	b.secondary_ratio = 1.0
	b.mask = q.target_hurt_mask
	b.knockback = knockback
	b.statuses = statuses
	var hits := b.detonate(q, center)
	if hits > 0 and fx_kind != &"":
		_star(_target_pos() + Vector3.UP, 1.0)
	return hits

## Lớp hình va chạm tầng Mạnh (spec "3 tầng va chạm"), không gây sát thương (gọi _blast riêng):
## vòng màu r × 1,25 + vòng trắng r × 1,7 trễ 0,08 s, sao chớp ×1,2, vết nứt r viền sáng 1,8 s,
## 28 mảnh, 18 tia, 12 khói, 20 bụi vòng, 14 tàn, quầng đất r × 3.
func _strong_fx(center: Vector3, radius: float, kind: StringName, tint: Color, shard := &"chitin") -> void:
	var p := _on_ground(center)
	var w := world()
	_shock(p, radius * 1.25, kind)
	get_tree().create_timer(0.08, false).timeout.connect(func() -> void:
		if is_instance_valid(w):
			QueenFx.shockwave(w, p, radius * 1.7, &"white"))
	_star(p + Vector3.UP, 1.2)
	# Blend cộng trên sàn sáng: giảm alpha so với spec (a 1) để không phủ trắng cả vùng.
	QueenFx.glow(w, &"p_glow_ground", p, 0.16, radius * 1.2, Color(1, 0.95, 0.8, 0.5))
	QueenFx.glow(w, &"p_glow_ground", p, 0.45, radius * 3.0, Color(tint, 0.35))
	var crack := QueenFx.ground(w, StringName("fx_crack_%d" % randi_range(0, 2)), p, radius, 1.8, 0.6,
		&"fx_crack", randf() * TAU)
	if crack:
		crack.stop()
		crack.frame = 1
		QueenFx.glow(w, &"p_glow_ground", p, 1.8, radius * 0.9, Color(tint, 0.5))
	QueenFx.burst(w, StringName("p_shard_" + str(shard)), p + Vector3.UP * 0.3, 28, 10.0, 1.2, -24.0, 1.3,
		Color.WHITE, 80.0)
	QueenFx.burst(w, &"p_spark_streak", p + Vector3.UP * 0.4, 18, 10.0, 0.3, 0.0, 1.3, tint, 85.0)
	QueenFx.burst(w, &"p_smoke_puff", p + Vector3.UP * 0.4, 12, 1.5, 1.2, 0.5, 2.0,
		Color(0.31, 0.25, 0.16, 0.45), 80.0, Vector3.UP, true, 2.5)
	var dust := QueenFx.burst(w, &"p_smoke_puff", p + Vector3.UP * 0.15, 20, 9.0, 0.7, 0.0, 1.6,
		Color(0.55, 0.48, 0.33, 0.6), 90.0, Vector3.RIGHT, true, 2.0)
	if dust:
		dust.flatness = 1.0
		dust.spread = 180.0
		dust.damping_min = 8.0
		dust.damping_max = 12.0
	QueenFx.burst(w, &"p_ember", p + Vector3.UP * 0.3, 14, 2.5, 1.2, 1.5, 1.5, Color.WHITE, 60.0)

## Boss hạ thấp px điểm ảnh (kiệt sức) trong duration giây rồi về chỗ.
func _sag(px: float, duration: float) -> void:
	var spr := q.sprite
	if spr == null:
		return
	var base: Vector2 = spr.get_meta(&"recoil_base", spr.offset)
	spr.set_meta(&"recoil_base", base)
	var tw := spr.create_tween()
	tw.tween_property(spr, "offset:y", base.y - px, 0.25).set_ease(Tween.EASE_OUT)
	tw.tween_interval(maxf(duration - 0.5, 0.0))
	tw.tween_property(spr, "offset:y", base.y, 0.25)

func _cleanup() -> void:
	for n in _spawned:
		if is_instance_valid(n) and not n.is_queued_for_deletion():
			# Vạch báo tự hủy theo thời gian; chỉ dọn ngay khi chiêu bị hủy.
			if n is QueenGroundMarker and not _cancelled:
				continue
			n.queue_free()
	_spawned.clear()
