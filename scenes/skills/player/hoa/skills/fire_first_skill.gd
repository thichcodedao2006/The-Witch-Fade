class_name FireFistSkill
extends SkillInstance

## HOA-09 Hỏa Quyền. Nhịp: gồng (chỉ vòng báo dưới đất) → nắm đấm lửa bay từ tay ra →
## mặt đốt ngón chạm mục tiêu: hit (nắm đấm ép lại + vòng xung kích trước mặt), sóng xung kích
## dưới đất, nổ, dừng hình, rung camera.
## Bị Hurt/Dead trong lúc gồng: hủy đòn, trả hồi chiêu (giống nhịp gồng của Tàn Lửa).
## Tụ lực (cast_mode AIM_RELEASE): giữ phím thì người chơi vào thế gồng (charge_start_anim, một lần)
## rồi giữ lực (charge_anim, lặp), lửa tụ ở nắm tay phải. Thanh vòng cung nhỏ trên đầu (ChargeArc)
## đầy dần qua 3 nấc. Chưa hiện gì của skill cho tới khi thả; tụ đầy thì thanh nảy một nhịp ngắn rồi tự đấm.
## Thả ra: đấm mạnh hơn, nổ rộng hơn, đẩy xa hơn và hất lên. Số liệu tụ lực nằm trong FireFistSkillData.
## Đấm về phía camera (down…): nắm đấm được hạ thấp, đẩy xa thêm và vệt lửa thu ngắn theo góc nhìn
## để không đè lên người chơi. Chỉ đổi phần hình, vùng trúng và vụ nổ giữ nguyên.
## Đấm bay: đang giữ phím mà bấm đánh thường → nắm đấm bay xa theo hướng chuột (_launch), nổ ở kẻ địch
## đầu tiên / tường / cuối tầm. Số liệu trong FireFistSkillData, nhóm "Đấm bay".

const ANIM_FIST := &"fist"
const ANIM_HIT := &"hit"
const ANIM_MARK := &"mark"
const ANIM_SHOCK := &"shock"
const CHARGE_SRC := &"hoa09:charge"
## Cue tiếng nổ. Không đặt tên theo id skill, để đấm bay kêu lúc nổ chứ không phải lúc ra chiêu.
const EXPLODE_SOUND := &"hoa_fist_explode"

@export_group("VFX")
## HOA-09_frames.tres
@export var frames: SpriteFrames
@export var pixel_size := 0.03125
@export var show_mark := true
## Tâm nắm đấm trong frame fist (64×48) và hit (96×64), tính từ góc trái trên.
@export var fist_center_px := Vector2(44, 24)
@export var hit_center_px := Vector2(40, 32)
## mark / shock được vẽ cho bán kính này (m); bán kính khác thì phóng theo.
@export var art_radius := 1.0

@export_group("Nắm đấm bay")
## m/s. Tầm 1,5 m → bay khoảng 0,08 s.
@export var fly_speed := 14.0
@export var min_fly_time := 0.06
## Nửa bề dài nắm đấm (m): dừng khi mặt đốt ngón chạm tâm mục tiêu.
@export var fist_half := 0.4

@export_group("Nắm đấm theo góc camera")
## Thu ngắn vệt lửa theo góc nhìn: đấm ngang giữ nguyên, đấm lên / xuống thì ngắn lại.
@export var foreshorten_fist := true
## Không thu ngắn quá tỉ lệ này (giữ nắm đấm còn đọc được).
@export_range(0.2, 1.0) var fist_min_length := 0.55
## Đấm thẳng về phía camera: hạ nắm đấm xuống chừng này mét (hướng chéo thì theo tỉ lệ).
@export var fist_drop_toward_cam := 0.35
## Đấm thẳng về phía camera: nắm đấm sinh ra xa thêm chừng này mét (không vượt điểm chạm).
@export var fist_push_toward_cam := 0.5

@export_group("Đấm bay")
## effects/fire_fist_trail.tscn: quầng sáng dưới đất (Glow) và tia lửa rơi lại phía sau (Sparks).
@export var trail_scene: PackedScene
@export var spark_texture: Texture2D
## Số bóng mờ kéo theo sau nắm đấm và khoảng cách giữa chúng (m).
@export var ghost_count := 4
@export var ghost_gap := 0.42

@export_group("Cảm giác đòn")
## Dừng hình khi trúng (giây thật). Mỗi mục tiêu phụ cộng thêm, tối đa hitstop_max.
@export var hitstop_time := 0.09
@export var hitstop_per_extra := 0.015
@export var hitstop_max := 0.14
## Đấm hụt vẫn dừng hình nhẹ (0 = không).
@export var hitstop_miss := 0.0
@export var shake_strength := 0.2
@export var shake_duration := 0.2

@export_group("Tụ lực")
## Anim vào thế gồng, chạy một lần khi bắt đầu giữ phím (tên gốc, không kèm hướng). Trống = bỏ qua.
@export var charge_start_anim := &"punch_charge_start"
## Độ dài charge_start_anim (giây): 4 khung / 14 fps. Hết thời gian này thì chuyển sang charge_anim.
@export var charge_start_time := 0.2857
## Anim giữ lực (lặp) trong lúc giữ phím (tên gốc, không kèm hướng).
@export var charge_anim := &"punch_charge"
## Độ cao thanh tụ lực trên chân người chơi (m).
@export var charge_bar_height := 3.0
## Nắm đấm và hiệu ứng trúng to tối đa chừng này lần khi tụ đầy.
@export var charge_fist_scale := 1.6
## Dừng hình và rung khi trúng nhân thêm tối đa (1 + giá trị) lần khi tụ đầy.
@export var charge_hitstop_bonus := 0.8
@export var charge_shake_bonus := 1.5
## Tiếng nạp lực, phát lặp suốt lúc giữ phím (tự bật loop trên bản sao), cao dần theo mức tụ.
@export var charge_sound: AudioStream
@export_range(-40, 12) var charge_sound_db := -4.0
## Cao độ lúc mới nạp → lúc tụ đầy.
@export var charge_pitch_from := 1.0
@export var charge_pitch_to := 1.2

var _charge_bar: ChargeArc
## true khi đang chạy charge_start_anim, chờ chuyển sang charge_anim.
var _charge_in_start := false
var _charge_snd: AudioStreamPlayer3D
## Lần thi triển kế tiếp là đấm bay. _execute() đọc rồi xóa ngay.
var _fly_next := false

func get_cooldown_delay() -> float:
	var d := data as FireFistSkillData
	return d.windup if d else 0.0

func _execute(level: int, dir: Vector3, _target: Vector3) -> void:
	var d := data as FireFistSkillData
	if d == null:
		push_warning("%s: cần FireFistSkillData" % skill_id)
		return
	dir.y = 0.0
	dir = dir.normalized() if dir.length_squared() > 0.0001 else caster.forward()
	var fly := _fly_next
	_fly_next = false
	var k := d.get_charge_ratio(charge_time)
	AudioManager.play_at(&"player_fist_punch", caster.global_position)   # tiếng người chơi tung đấm
	if not fly:
		AudioManager.play_at(EXPLODE_SOUND, caster.global_position)
	var r := _radius(d, level, k)
	var max_fly := 0.0 if fly else maxf(d.get_reach(level) / maxf(fly_speed, 0.1), min_fly_time)
	caster.lock_movement(d.windup + max_fly + 0.1)

	# 1. Gồng: chỉ vòng báo tại chỗ dự kiến nổ
	var mark: AnimatedSprite3D = null
	if show_mark and not fly:
		var guess := _find_primary(d, level, dir)
		mark = _spawn_flat(ANIM_MARK, _blast_center(d, level, dir, guess), r)
	await get_tree().create_timer(d.windup, false).timeout
	if is_instance_valid(mark):
		mark.queue_free()
	if not _still_casting():
		_cancel()
		return
	if fly:
		_launch(d, level, dir, k)
		return

	# 2. Nắm đấm bay từ tay tới khi mặt đốt ngón chạm tâm nổ
	var primary := _find_primary(d, level, dir)
	var center := _blast_center(d, level, dir, primary)
	var to_cam := _toward_camera(dir)            # 0 = ngang / lên, 1 = thẳng về phía camera
	var hand := get_cast_origin(dir)
	hand.y -= fist_drop_toward_cam * to_cam
	var dist := maxf(Vector2(center.x - hand.x, center.z - hand.z).length() - fist_half, 0.05)
	var contact := hand + dir * dist
	# Về phía camera: sinh ra xa thêm, nhưng luôn trước điểm chạm
	var start := hand + dir * minf(fist_push_toward_cam * to_cam, maxf(dist - 0.05, 0.0))
	var fly_time := maxf(start.distance_to(contact) / maxf(fly_speed, 0.1), min_fly_time)

	var fist := _spawn_aligned(ANIM_FIST, start, dir, fist_center_px, true)
	if fist:
		fist.scale = Vector3.ONE * lerpf(1.0, charge_fist_scale, k)
		if foreshorten_fist:
			fist.scale.x *= _screen_length(dir)  # trục x của sprite = hướng đấm trên màn hình
		var tw := fist.create_tween()
		tw.tween_property(fist, "global_position", contact, fly_time)
	await get_tree().create_timer(fly_time, false).timeout
	if is_instance_valid(fist):
		fist.queue_free()
	if not is_instance_valid(caster) or not is_inside_tree():
		return
	if primary and not _is_target(primary):
		primary = null
	_hit(d, level, dir, primary, contact, k, _blast_center(d, level, dir, primary), caster.global_position)

## center: tâm nổ trên mặt đất. origin: chỗ đứng lúc đấm (gốc của hướng đẩy lùi).
func _hit(d: FireFistSkillData, level: int, dir: Vector3, primary: HurtArea3D, contact: Vector3,
		k: float, center: Vector3, origin: Vector3, power_ratio := 1.0, push_ratio := 1.0) -> void:
	var r := _radius(d, level, k)

	# VFX trước, dừng hình sau: màn hình đứng lại đúng frame nắm đấm vừa chạm
	var hit_fx := _spawn_aligned(ANIM_HIT, contact, dir, hit_center_px, false)
	if hit_fx:
		hit_fx.scale = Vector3.ONE * lerpf(1.0, charge_fist_scale, k)
	_spawn_flat(ANIM_SHOCK, center, r)

	var b := AreaBlast.new()
	b.source = caster
	b.skill_id = data.id
	b.element = data.element
	b.power = data.get_power(level) * lerpf(1.0, d.charge_power_mult, k) * power_ratio
	b.radius = r
	b.secondary_ratio = d.secondary_ratio
	b.mask = caster.target_hurt_mask
	b.statuses = _burn_list(d.burn_status, d.get_burn_stacks(level))
	b.knockback = data.get_knockback(level) * lerpf(1.0, d.charge_knockback_mult, k) * push_ratio
	b.knockup = (data.get_knockup(level) + d.charge_knockup * k) * push_ratio
	b.knockback_origin = origin
	var blast_at := primary.global_position if primary else Vector3(center.x, contact.y, center.z)
	var creatures := _creature_count(b, blast_at, primary)   # đếm trước khi nổ (sau nổ mục tiêu chết bị loại)
	var count := b.detonate(caster, blast_at, primary)

	# Dừng hình chỉ khi trúng sinh vật: đấm vào vật cản (khúc gỗ, bụi gai…) không đứng hình,
	# tránh cảm giác giật mỗi lần đánh vật cản.
	var stop := hitstop_miss
	if creatures > 0:
		stop = minf(hitstop_time + hitstop_per_extra * (creatures - 1), hitstop_max)
		stop *= 1.0 + charge_hitstop_bonus * k
	if stop > 0.0:
		ScreenFX.hitstop(stop)
	var shake := (shake_strength if count > 0 else shake_strength * 0.4) * (1.0 + charge_shake_bonus * k)
	get_tree().call_group(Constants.Groups.CAMERA_RIG, &"shake", shake,
		shake_duration * (1.0 + 0.5 * k))

# ---------- Đấm bay ----------

func on_attack_while_aiming() -> bool:
	_fly_next = true
	return true

## Tầm đấm đo từ người chơi, không phải từ nắm tay.
func get_aim_origin(_dir: Vector3) -> Vector3:
	return caster.global_position

func _launch(d: FireFistSkillData, level: int, dir: Vector3, k: float) -> void:
	var origin := caster.global_position
	var hand := get_cast_origin(dir)
	var hand_dist := Vector2(hand.x - origin.x, hand.z - origin.z).length()
	# Kẻ địch / tường sát người, nằm trước chỗ nắm đấm hiện ra: nổ ngay
	if _sweep(d, level, dir, Vector3(origin.x, hand.y, origin.z), hand_dist, k, origin):
		return
	if frames == null or trail_scene == null:
		push_warning("%s: thiếu frames hoặc trail_scene" % skill_id)
		return
	var fist := _spawn_aligned(ANIM_FIST, hand, dir, fist_center_px, true)
	var size := lerpf(1.0, charge_fist_scale, k)
	fist.scale = Vector3.ONE * size
	if foreshorten_fist:
		fist.scale.x *= _screen_length(dir)
	_add_ghosts(fist)

	var root := spawn_effect(trail_scene, hand)
	fist.reparent(root)
	var glow := root.get_node(^"Glow") as Node3D
	glow.position.y = origin.y - hand.y + 0.03
	glow.scale = Vector3.ONE * size
	root.reset_physics_interpolation()
	CutsceneDirector.join_world_hold(root)
	tree_exiting.connect(root.queue_free)        # tháo skill giữa đường: nắm đấm mất theo
	Vfx.burst(world(), spark_texture, hand, 14, 3.0, 0.5, 0.12)

	var dist := maxf(d.fly_range - hand_dist, 0.1)
	var tw := root.create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	tw.tween_method(func(m: float) -> void:
		if not is_instance_valid(caster):
			root.queue_free()
			return
		var from := root.global_position
		var to := hand + dir * m
		if _sweep(d, level, dir, from, from.distance_to(to) + fist_half, k, origin):
			tw.kill()
			_end_flight(root, fist)
			return
		root.global_position = to
		for i in fist.get_child_count():
			(fist.get_child(i) as Node3D).visible = m > ghost_gap * size * (i + 1)
		if m >= dist:
			_explode_far(d, level, dir, null, to, k, origin)
			_end_flight(root, fist)
	, 0.0, dist, dist / maxf(d.fly_speed, 0.1))

## Dò đoạn length mét phía trước from: có tường hay kẻ địch thì nổ và trả về true.
func _sweep(d: FireFistSkillData, level: int, dir: Vector3, from: Vector3, length: float,
		k: float, origin: Vector3) -> bool:
	var wall: Variant = Ground.ray(caster, from, from + dir * length)
	# Có tường: chỉ dò quá mặt tường một chút, đủ trúng vật cản có máu mà không đánh xuyên tường
	var reach := length if wall == null else from.distance_to(wall) + 0.2
	var primary := _nearest_in_box(Vector3(from.x, from.y - 1.0, from.z), dir, reach, d.get_width(level))
	if primary == null and wall == null:
		return false
	var along := (primary.global_position - from).dot(dir) if primary else reach - 0.2
	_explode_far(d, level, dir, primary, from + dir * maxf(along - fist_half, 0.0), k, origin)
	return true

func _explode_far(d: FireFistSkillData, level: int, dir: Vector3, primary: HurtArea3D,
		contact: Vector3, k: float, origin: Vector3) -> void:
	var center := Ground.snap(caster, primary.global_position if primary else contact)
	AudioManager.play_at(EXPLODE_SOUND, contact)
	ReactionFx.glow(world(), contact, 1.9 * lerpf(1.0, charge_fist_scale, k),
		Color(ReactionFx.FIRE_GLOW, 0.65), [[Color(ReactionFx.FIRE_GLOW, 0.0), 0.3]])
	Vfx.burst(world(), spark_texture, contact, roundi(18 + 20 * k), 4.0, 0.7, 0.12)
	_hit(d, level, dir, primary, contact, k, center, origin, d.fly_power_ratio, d.fly_push_ratio)

## Nắm đấm biến mất ngay, tia lửa còn lại rơi hết rồi mới xóa.
func _end_flight(root: Node3D, fist: Node3D) -> void:
	fist.queue_free()
	Vfx.fade_trail(root)

func _add_ghosts(fist: AnimatedSprite3D) -> void:
	for i in range(1, ghost_count + 1):
		var g := Vfx.make_sprite(frames, ANIM_FIST, pixel_size, fist.offset, false)
		g.alpha_cut = SpriteBase3D.ALPHA_CUT_DISABLED
		g.flip_v = fist.flip_v
		g.modulate.a = 0.34 - 0.065 * i
		g.position = Vector3(-ghost_gap * i, 0.0, -0.01 * i)
		g.scale = Vector3.ONE * (1.0 - 0.1 * i)
		g.visible = false
		fist.add_child(g)
		g.play(ANIM_FIST)

## Số mục tiêu không phải vật cản (ObstacleHurtArea3D) mà vụ nổ sẽ trúng.
func _creature_count(b: AreaBlast, at: Vector3, primary: HurtArea3D) -> int:
	var targets := b.find_targets(caster, at)
	if primary and b._is_target(primary) and not targets.has(primary):
		targets.append(primary)
	var n := 0
	for h in targets:
		if not (h is ObstacleHurtArea3D):
			n += 1
	return n

## Bán kính nổ theo cấp và mức tụ lực (0..1).
func _radius(d: FireFistSkillData, level: int, k: float) -> float:
	return d.get_blast_radius(level) * lerpf(1.0, d.charge_radius_mult, k)

# ---------- Góc camera ----------

## 0 khi đấm ngang hoặc ra xa camera (up), 1 khi đấm thẳng về phía camera (down).
func _toward_camera(dir: Vector3) -> float:
	var cam := caster.get_viewport().get_camera_3d() if is_instance_valid(caster) else null
	if cam == null:
		return 0.0
	var into := -cam.global_basis.z               # hướng nhìn của camera = "lên" trên màn hình
	into.y = 0.0
	if into.length_squared() < 0.0001:
		return 0.0
	return clampf(-dir.dot(into.normalized()), 0.0, 1.0)

## Độ dài trên màn hình của một đoạn ngang dài 1 theo dir (ngang = 1, lên / xuống ngắn hơn).
func _screen_length(dir: Vector3) -> float:
	var cam := caster.get_viewport().get_camera_3d() if is_instance_valid(caster) else null
	if cam == null:
		return 1.0
	var cb := cam.global_basis
	var v := Vector2(dir.dot(cb.x), dir.dot(cb.y)).length()
	return clampf(v, fist_min_length, 1.0)

# ---------- Tụ lực ----------

func charge_begin() -> void:
	var d := data as FireFistSkillData
	if d == null or caster == null:
		return
	_fly_next = false
	if caster.stats:
		caster.stats.add_modifier(Constants.Stat.MOVE_SPEED, Constants.ModifierOp.MULTIPLY,
			d.charge_move_speed, CHARGE_SRC)
	# Vào thế gồng trước (một lần), charge_update() chuyển sang anim giữ lực khi hết charge_start_time
	_charge_in_start = charge_start_anim != &"" and charge_start_time > 0.0
	if _charge_in_start:
		caster.play_overlay_animation(String(charge_start_anim), 3600.0)
	elif charge_anim != &"":
		caster.play_overlay_animation(String(charge_anim), 3600.0)   # tới khi charge_end gỡ
	_charge_bar = ChargeArc.new()
	add_child(_charge_bar)
	_charge_bar.setup(caster, charge_bar_height)
	_start_charge_sound()

func charge_update(held: float) -> void:
	var d := data as FireFistSkillData
	if d == null:
		return
	if _charge_in_start and held >= charge_start_time:
		_charge_in_start = false
		if is_instance_valid(caster) and charge_anim != &"":
			caster.play_overlay_animation(String(charge_anim), 3600.0)   # lặp tới khi charge_end gỡ
	if is_instance_valid(_charge_bar):
		_charge_bar.set_ratio(d.get_charge_ratio(held))
	if is_instance_valid(_charge_snd):
		_charge_snd.pitch_scale = lerpf(charge_pitch_from, charge_pitch_to, d.get_charge_ratio(held))

## Tụ đầy, thanh nảy thêm charge_full_hold giây rồi tự đấm (charge_auto_release trong FireFistSkillData).
func should_auto_release(held: float) -> bool:
	var d := data as FireFistSkillData
	return d != null and d.is_charge_ready(held)

func charge_end(_casted: bool) -> void:
	_charge_in_start = false
	if is_instance_valid(caster):
		if caster.stats:
			caster.stats.remove_by_source(CHARGE_SRC)
		caster.clear_overlay_animation()
	if is_instance_valid(_charge_bar):
		_charge_bar.queue_free()
	_charge_bar = null
	_stop_charge_sound()

## Tiếng nạp: player 3D gắn vào người chơi (đi theo), bus SFX, lặp tới khi charge_end.
func _start_charge_sound() -> void:
	_stop_charge_sound()
	if charge_sound == null or not is_instance_valid(caster):
		return
	var s := charge_sound.duplicate() as AudioStream
	if s is AudioStreamMP3:
		(s as AudioStreamMP3).loop = true
	elif s is AudioStreamOggVorbis:
		(s as AudioStreamOggVorbis).loop = true
	elif s is AudioStreamWAV:
		(s as AudioStreamWAV).loop_mode = AudioStreamWAV.LOOP_FORWARD
	var p := AudioStreamPlayer3D.new()
	p.stream = s
	p.bus = &"SFX"
	p.volume_db = charge_sound_db
	p.pitch_scale = charge_pitch_from
	p.unit_size = 12.0                       # gần bằng cue 3D của AudioManager (6 × 2)
	p.max_distance = 60.0
	p.attenuation_filter_db = -6.0
	p.panning_strength = 0.5
	caster.add_child(p)
	p.position = Vector3.UP * 1.0
	p.play()
	_charge_snd = p

## Tắt nhanh (nhỏ dần 0.08 s) để không bị "tách" tiếng rồi xoá.
func _stop_charge_sound() -> void:
	if not is_instance_valid(_charge_snd):
		_charge_snd = null
		return
	var p := _charge_snd
	_charge_snd = null
	var tw := p.create_tween()
	tw.tween_property(p, "volume_db", -60.0, 0.08)
	tw.tween_callback(p.queue_free)

# ---------- Tìm mục tiêu ----------

## Mục tiêu gần nhất (theo hướng đấm) trong hộp dài reach, rộng width phía trước.
func _find_primary(d: FireFistSkillData, level: int, dir: Vector3) -> HurtArea3D:
	return _nearest_in_box(caster.global_position, dir, d.get_reach(level), d.get_width(level))

## Mục tiêu gần nhất trong hộp cao 2 m, dài reach, rộng width, bắt đầu từ origin (mặt đất).
func _nearest_in_box(origin: Vector3, dir: Vector3, reach: float, width: float) -> HurtArea3D:
	var shape := BoxShape3D.new()
	shape.size = Vector3(width, 2.0, reach)
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = shape
	q.transform = Transform3D(Basis.looking_at(dir, Vector3.UP),
		origin + dir * reach * 0.5 + Vector3.UP)
	q.collision_mask = caster.target_hurt_mask
	q.collide_with_areas = true
	q.collide_with_bodies = false
	var best: HurtArea3D = null
	var best_d := INF
	for hit in caster.get_world_3d().direct_space_state.intersect_shape(q, 16):
		var hurt := hit.collider as HurtArea3D
		if hurt == null or not _is_target(hurt):
			continue
		var along := (hurt.global_position - origin).dot(dir)
		if along < best_d:
			best_d = along
			best = hurt
	return best

## Tâm nổ trên mặt đất: tại mục tiêu chính, không có thì cuối tầm.
func _blast_center(d: FireFistSkillData, level: int, dir: Vector3, primary: HurtArea3D) -> Vector3:
	var origin := caster.global_position
	var p := primary.global_position if primary else origin + dir * d.get_reach(level)
	return Vector3(p.x, origin.y, p.z)

func _is_target(hurt: HurtArea3D) -> bool:
	return is_instance_valid(hurt) and hurt.owner != caster \
		and hurt.health != null and not hurt.health.is_dead

# ---------- VFX ----------

## Sprite song song màn hình, hướng +X theo dir trên màn hình, tâm nắm đấm đặt tại pos.
## loop = true: không tự hủy (nắm đấm bay, code tự xóa khi chạm).
func _spawn_aligned(anim: StringName, pos: Vector3, dir: Vector3, center_px: Vector2,
		loop: bool) -> AnimatedSprite3D:
	if frames == null or not frames.has_animation(anim):
		return null
	var tex := frames.get_frame_texture(anim, 0)
	# offset: đưa tâm nắm đấm (thay vì tâm frame) về gốc node
	var offset := Vector2(tex.get_width() * 0.5 - center_px.x, tex.get_height() * 0.5 - center_px.y)
	var s: AnimatedSprite3D
	if loop:
		s = Vfx.spawn(world(), frames, anim, pos, pixel_size, offset, false)
	else:
		s = Vfx.spawn_once(world(), frames, anim, pos, pixel_size, offset, false)
	Vfx.orient_to_screen(s, dir)
	var cam := s.get_viewport().get_camera_3d()
	if cam:
		s.flip_v = dir.dot(cam.global_basis.x) < 0.0     # đấm sang trái: giữ ngón cái ở dưới
	return s

## Sprite nằm phẳng trên đất (axis Y), không cắt alpha để giữ vết cháy mờ.
func _spawn_flat(anim: StringName, ground_pos: Vector3, radius: float) -> AnimatedSprite3D:
	if frames == null or not frames.has_animation(anim):
		return null
	var s := Vfx.make_sprite(frames, anim, pixel_size, Vector2.ZERO, false)
	s.axis = Vector3.AXIS_Y
	s.alpha_cut = SpriteBase3D.ALPHA_CUT_DISABLED
	s.render_priority = -1
	world().add_child(s)
	s.global_position = ground_pos + Vector3.UP * 0.02
	s.scale = Vector3.ONE * (radius / art_radius)
	s.play(anim)
	if not frames.get_animation_loop(anim):
		s.animation_finished.connect(s.queue_free)
	return s

# ---------- Nội bộ ----------

## Hurt / Dead rời state Cast sẽ gọi unlock_movement(): coi như bị ngắt.
func _still_casting() -> bool:
	return is_inside_tree() and is_instance_valid(caster) and caster.is_movement_locked()

func _cancel() -> void:
	var sc := get_parent() as SkillCaster
	if sc:
		sc.clear_cooldown(data.id)

static func _burn_list(status: StatusData, stacks: int) -> Array[StatusData]:
	var out: Array[StatusData] = []
	if status:
		for i in stacks:
			out.append(status)
	return out
