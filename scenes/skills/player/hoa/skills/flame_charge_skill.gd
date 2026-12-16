class_name FlameChargeSkill
extends SkillInstance

## HOA-02 Hỏa Tốc. Lướt theo phím di chuyển (không giữ phím: theo hướng đang nhìn), giống lướt thường.
## Bất tử khi lướt. Chạm quái phía trước thì dừng ngay, húc và nổ tại đó; không chạm gì thì nổ ở cuối đường.
## (Tạm bỏ va chạm thân với lớp enemy để không bị kẹt khi sượt qua quái bên cạnh; quái phía trước dò bằng HurtArea.)
## Hình: đạp vỡ đất ở điểm xuất phát (crack_heavy nằm phẳng + kick) + rung màn hình → cụm lửa mềm (puff)
## rải sau lưng → FlameTrail đặt các đám lửa đất theo bước chân.
## Điểm dừng (chạm quái, tường hoặc hết quãng): húc vai (shoulder_bash), tới khung trúng thì nổ phía trước:
## sát thương + Cháy + Choáng nhẹ, rồi kích Bùng nổ; trúng ít nhất 1 quái thì dừng hình (hitstop).
## Xong trao buff qua SkillEmpower.

const ANIM_AURA := &"aura"
const ANIM_KICK := &"kick"
const ANIM_CRACK := &"crack_heavy"
const ANIM_CRACK_OLD := &"crack"
const ANIM_PUFF := &"puff"
const ANIM_BLAST := &"blast"
const ANIM_BLAST_GROUND := &"blast_ground"

## flame_trail.tscn
@export var trail_scene: PackedScene

@export_group("Húc vai")
## Anim người chơi khi tới cuối đường (8 khung, 16 fps). Để trống: không đổi anim.
@export var bash_anim: StringName = &"shoulder_bash"
## Từ lúc bắt đầu húc tới khung trúng (khung 2 / 16 fps = 0,125 s) thì nổ.
@export var bash_impact_time := 0.125
## Khóa di chuyển thêm sau khi nổ (giây) để anim húc chạy được phần hồi.
@export var bash_recover := 0.2
## Dừng hình khi vụ nổ trúng ít nhất 1 quái (giây thật). 0 = tắt.
@export var hitstop_time := 0.08
## Dò quái phía trước khi lướt: tâm vùng dò cách người chơi bấy nhiêu mét theo hướng lướt.
@export var bump_ahead := 0.45
## Bán kính vùng dò quái (m). 0: dùng nửa bề rộng vệt lửa (area_size.y / 2).
@export var bump_radius := 0.0

@export_group("VFX")
## HOA-02_frames.tres
@export var frames: SpriteFrames
@export var pixel_size := 0.03125
## kick 96×64, neo mặt đất (48, 50) → (0, 18). aura 48×48, chân (24, 41) → (0, 17).
@export var kick_offset := Vector2(0, 18)
@export var show_aura := false
@export var aura_offset := Vector2(0, 17)

@export_group("VFX/Vỡ đất")
## Vết nứt giữ ở khung cuối bấy nhiêu giây rồi mờ dần trong crack_fade giây.
@export var crack_hold := 1.2
@export var crack_fade := 0.8
@export var crack_scale := 1.0
@export var shake_strength := 0.25
@export var shake_duration := 0.2

@export_group("VFX/Nổ")
## blast 128×128, neo đáy (64, 112) → (0, 48).
@export var blast_offset := Vector2(0, 48)
## blast_ground vẽ 4 m. Nhân thêm theo bán kính: scale = bán kính / 2 × hệ số này.
@export var blast_ground_scale := 1.0
@export var blast_ground_hold := 0.3
@export var blast_ground_fade := 0.5
@export var blast_shake_strength := 0.45
@export var blast_shake_duration := 0.25

@export_group("VFX/Cụm lửa sau lưng")
## Khoảng cách giữa hai cụm puff dọc đường lướt (m).
@export var puff_spacing := 0.2
## Độ cao cụm lửa (m): ngẫu nhiên trong khoảng này.
@export var puff_height := Vector2(0.55, 0.9)
@export var puff_scale := Vector2(0.8, 1.15)
## Lệch ngẫu nhiên quanh đường lướt (m).
@export var puff_jitter := 0.12

@export_group("Lướt")
## Lớp va chạm bỏ qua khi lướt để đi xuyên thân quái. 8 = layer 4 "enemy".
@export_flags_3d_physics var pass_through_mask := 8
## Giữ bất tử thêm sau khi nổ (giây).
@export var iframe_tail := 0.1
## Độ cao tâm vùng dò quái so với chân (m).
@export var hit_height := 0.5

func _execute(level: int, dir: Vector3, _target: Vector3) -> void:
	var d := data as FlameChargeSkillData
	if d == null:
		push_warning("%s: cần FlameChargeSkillData" % skill_id)
		return
	dir = _dash_dir(dir)
	var dist := d.get_distance(level)
	var speed := maxf(d.dash_speed, 0.1)

	caster.lock_movement(dist / speed + bash_impact_time + bash_recover + 0.05)
	_set_invulnerable(true)
	var old_mask := caster.collision_mask
	caster.collision_mask = old_mask & ~pass_through_mask

	var start := caster.global_position
	_kick_off(start, dir)
	var trail := spawn_entity(trail_scene, start, level, dir) as FlameTrail if trail_scene else null
	var aura := _attach_aura()
	var moved := 0.0
	var puff_acc := 0.0
	var died := false

	while moved < dist:
		await get_tree().physics_frame
		if not is_instance_valid(caster) or not is_inside_tree():
			return
		if caster.health and caster.health.is_dead:
			died = true
			break
		var step := minf(speed * get_physics_process_delta_time(), dist - moved)
		var from := caster.global_position
		var blocked := _move(dir * step)
		var to := caster.global_position
		moved += step
		puff_acc = _lay_puffs(from, to, puff_acc)
		if is_instance_valid(trail):
			trail.extend_to(to)
		if blocked or _enemy_ahead(d, level, dir):
			break

	caster.collision_mask = old_mask
	if is_instance_valid(aura):
		aura.queue_free()
	if died:
		caster.unlock_movement()
		_set_invulnerable(false)
		return

	# ---- Cuối đường: húc vai, tới khung trúng thì nổ phía trước.
	if bash_anim != &"":
		var bash_len := caster.get_animation_length(String(bash_anim))
		if bash_len > 0.0:
			caster.play_overlay_animation(String(bash_anim), bash_len)
	caster.lock_movement(bash_impact_time + bash_recover)
	if bash_impact_time > 0.0:
		await get_tree().create_timer(bash_impact_time, false).timeout
		if not is_instance_valid(caster) or not is_inside_tree():
			return
	if not (caster.health and caster.health.is_dead):
		_explode(d, level, caster.global_position + dir * d.blast_forward, dir)

	var emp := caster.get_node_or_null("SkillEmpower") as SkillEmpower
	if emp:
		emp.grant(data.id, d.get_empower_ratio(level), d.empower_wait)

	if iframe_tail > 0.0:
		await get_tree().create_timer(iframe_tail, false).timeout
	if is_instance_valid(caster):
		_set_invulnerable(false)

## Hướng lướt: phím di chuyển như lướt thường, không theo chuột.
## SkillCaster vừa quay mặt nhân vật về phía chuột nên quay lại theo hướng lướt.
func _dash_dir(fallback: Vector3) -> Vector3:
	var dir := fallback
	var player := caster as PlayerCharacter
	if player:
		dir = player.get_dash_direction()        # WASD; không giữ phím: hướng đang nhìn
	dir.y = 0.0
	dir = dir.normalized() if dir.length_squared() > 0.0001 else caster.forward()
	caster.change_direction(BaseCharacter.direction_to(Vector3.ZERO, dir))
	return dir

## Đi một bước. Gặp dốc / mặt đất thì trượt theo, gặp tường thì dừng. true = bị chặn.
func _move(motion: Vector3) -> bool:
	for i in 2:
		var col := caster.move_and_collide(motion)
		if col == null:
			return false
		if col.get_normal().y > 0.7:
			motion = col.get_remainder().slide(col.get_normal())
		else:
			return true
	return false

## Vụ nổ cuối đường: sát thương + Cháy + Choáng cho mọi quái trong vùng, rồi kích Bùng nổ.
func _explode(d: FlameChargeSkillData, level: int, center: Vector3, dir: Vector3) -> void:
	var radius := d.get_blast_radius(level)
	_blast_vfx(center, radius, dir)
	AudioManager.play_at(&"HOA-02_explode", center)      # húc vai trúng → nổ lửa
	var hit_center := center + Vector3.UP * hit_height
	var blast := AreaBlast.new()
	blast.source = caster
	blast.skill_id = data.id
	blast.element = data.element
	blast.power = data.get_power(level)
	blast.radius = radius
	blast.secondary_ratio = 1.0                  # mọi quái trong vùng nhận đủ sát thương
	blast.mask = caster.target_hurt_mask
	blast.statuses = _burn_list(d.burn_status, d.get_burn_stacks(level))
	if d.stun_status:
		blast.statuses.append(d.stun_status)
	blast.knockback = d.blast_knockback
	blast.knockback_origin = caster.global_position
	blast.can_trigger_reaction = true
	var hits := blast.detonate(caster, hit_center)
	if d.detonate_burn:
		BurnBurst.detonate_area(caster, hit_center, radius, caster, caster.target_hurt_mask, data.id)
	if hits > 0 and hitstop_time > 0.0:
		ScreenFX.hitstop(hitstop_time)

## Có quái (còn sống) ngay phía trước hướng lướt không.
func _enemy_ahead(d: FlameChargeSkillData, level: int, dir: Vector3) -> bool:
	var finder := AreaBlast.new()                # chỉ mượn find_targets
	finder.source = caster
	finder.radius = bump_radius if bump_radius > 0.0 else d.get_width(level) * 0.5
	finder.mask = caster.target_hurt_mask
	var pos := caster.global_position
	for hurt in finder.find_targets(caster, pos + dir * bump_ahead + Vector3.UP * hit_height):
		var to := hurt.global_position - pos
		to.y = 0.0
		if to.dot(dir) > 0.0:                    # chỉ tính quái phía trước, bỏ quái đã ở sau lưng
			return true
	return false

# ---------- VFX ----------

## Điểm xuất phát: vết nứt lớn nằm phẳng + cú đạp bung lửa về phía sau + rung màn hình.
func _kick_off(pos: Vector3, dir: Vector3) -> void:
	AudioManager.play_at(&"HOA-02_crack", pos)          # dậm vỡ đất
	if frames:
		var crack := ANIM_CRACK if frames.has_animation(ANIM_CRACK) else ANIM_CRACK_OLD
		if frames.has_animation(crack):
			_spawn_flat(crack, pos, crack_scale, crack_hold, crack_fade, true)
		if frames.has_animation(ANIM_KICK):
			var k := Vfx.spawn_once(world(), frames, ANIM_KICK, pos, pixel_size, kick_offset)
			k.alpha_cut = SpriteBase3D.ALPHA_CUT_DISABLED
			_flip_by_dir(k, dir)
	if shake_strength > 0.0:
		get_tree().call_group(Constants.Groups.CAMERA_RIG, &"shake", shake_strength, shake_duration)

func _blast_vfx(center: Vector3, radius: float, dir: Vector3) -> void:
	if frames:
		if frames.has_animation(ANIM_BLAST_GROUND):
			_spawn_flat(ANIM_BLAST_GROUND, center, radius / 2.0 * blast_ground_scale,
				blast_ground_hold, blast_ground_fade, false)
		if frames.has_animation(ANIM_BLAST):
			var b := Vfx.spawn_once(world(), frames, ANIM_BLAST, center, pixel_size, blast_offset)
			b.alpha_cut = SpriteBase3D.ALPHA_CUT_DISABLED
			_flip_by_dir(b, dir)
	if blast_shake_strength > 0.0:
		get_tree().call_group(Constants.Groups.CAMERA_RIG, &"shake", blast_shake_strength, blast_shake_duration)

## Hình vẽ hướng sang phải: lật khi hướng lướt sang trái màn hình.
func _flip_by_dir(s: AnimatedSprite3D, dir: Vector3) -> void:
	var cam := s.get_viewport().get_camera_3d()
	if cam:
		s.flip_h = dir.dot(cam.global_basis.x) < 0.0

## Anim vẽ nhìn từ trên xuống: nằm phẳng (axis Y), chạy hết, giữ khung cuối rồi mờ dần.
func _spawn_flat(anim: StringName, pos: Vector3, scale: float, hold: float, fade: float,
		random_flip: bool) -> void:
	var s := Vfx.make_sprite(frames, anim, pixel_size, Vector2.ZERO, false)
	s.axis = Vector3.AXIS_Y
	s.alpha_cut = SpriteBase3D.ALPHA_CUT_DISABLED
	s.render_priority = -1
	s.flip_h = random_flip and randf() < 0.5
	world().add_child(s)
	s.global_position = pos + Vector3.UP * 0.02
	s.scale = Vector3.ONE * scale
	s.play(anim)
	s.animation_finished.connect(func() -> void:
		var tw := s.create_tween()
		tw.tween_interval(hold)
		tw.tween_property(s, "modulate:a", 0.0, fade)
		tw.tween_callback(s.queue_free))

## Rải cụm lửa mềm đều trên đoạn from → to. Trả về quãng dư để bước sau đặt tiếp.
func _lay_puffs(from: Vector3, to: Vector3, acc: float) -> float:
	if frames == null or not frames.has_animation(ANIM_PUFF) or puff_spacing <= 0.0:
		return 0.0
	var seg := to - from
	seg.y = 0.0
	var len := seg.length()
	if len <= 0.0001:
		return acc
	var dist_to_next := puff_spacing - acc
	while dist_to_next <= len:
		var p := from + seg * (dist_to_next / len)
		p += Vector3(randf_range(-puff_jitter, puff_jitter), randf_range(puff_height.x, puff_height.y),
			randf_range(-puff_jitter, puff_jitter))
		var s := Vfx.spawn_once(world(), frames, ANIM_PUFF, p, pixel_size)
		s.alpha_cut = SpriteBase3D.ALPHA_CUT_DISABLED
		s.scale = Vector3.ONE * randf_range(puff_scale.x, puff_scale.y)
		s.flip_h = randf() < 0.5
		dist_to_next += puff_spacing
	return puff_spacing - (dist_to_next - len)

func _attach_aura() -> AnimatedSprite3D:
	if not show_aura or frames == null or not frames.has_animation(ANIM_AURA):
		return null
	var a := Vfx.make_sprite(frames, ANIM_AURA, pixel_size, aura_offset, true)
	a.sorting_offset = -1.0
	caster.add_child(a)
	a.play(ANIM_AURA)
	return a

# ---------- Nội bộ ----------

func _set_invulnerable(on: bool) -> void:
	var p := caster as PlayerCharacter
	if p == null:
		return
	if on:
		p.set_invulnerable(true)
	elif not p.is_invulnerable():                # đang bất tử do trúng đòn thì để vòng đó tự tắt
		p.set_invulnerable(false)

static func _burn_list(status: StatusData, stacks: int) -> Array[StatusData]:
	var out: Array[StatusData] = []
	if status:
		for i in stacks:
			out.append(status)
	return out
