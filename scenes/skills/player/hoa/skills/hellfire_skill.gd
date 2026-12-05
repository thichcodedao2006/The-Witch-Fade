class_name HellfireSkill
extends SkillInstance

## HOA-07 Hỏa Ngục Bùng Nổ (tối thượng). Bốn pha:
##  1. Nghi thức: giữ thế giới (quái, đạn dừng logic, vẫn chạy animation), tối màn hình, camera lùi.
##     Người chơi vào thế tấn, đan chéo tay trước ngực (ritual_start → ritual). Vòng lửa vẽ dưới chân,
##     đốm lửa bật lên rồi xoáy về trên đầu thành cầu lửa; lúc tụ cầu người chơi đứng dậy, giơ tay
##     phải đỡ cầu (raise → hold). Người chơi bất tử, đứng yên.
##  2. Cầm cầu: thế giới chạy lại. Đi chậm (hold_walk), không lướt, không dùng skill / đòn nền.
##     Chuột trái hoặc nhấn lại phím chiêu để ném vào điểm ngắm (kẹp trong target_range).
##     Hết hold_time thì tự ném. Bị đánh trúng (kể cả lúc đang lấy đà ném): cầu vỡ, nổ yếu ngay dưới
##     chân, người chơi mất máu và kiệt sức lâu hơn.
##  3. Ném: anim throw (cong tay ra sau rồi quăng), cầu rời tay ở throw_release_time, lao thẳng xuống,
##     nhanh dần. Chạm đất: chớp trắng, dừng hình, rung, nổ + Cháy rồi Bùng nổ, hố nứt, vũng lửa.
##  4. Kiệt sức: không dùng skill / đòn nền một lúc. Đứng yên thì chạy anim exhausted, đi thì đi
##     bình thường. Hồi chiêu tính lại từ lúc cầu rời tay (hoặc lúc vỡ).

const HOLD_SRC := &"hoa07:hold"
const EXHAUSTED_SRC := &"hoa07:exhausted"
const LOOP_SECONDS := 3600.0                    # anim lặp phủ: đặt dài, skill tự tắt

enum Phase { IDLE, RITUAL, HOLD, THROW, FALL }
enum AnimMode { NONE, RITUAL, HOLD, EXHAUSTED }

## hellfire_zone.tscn (dùng cho cả hố nứt lẫn vũng lửa)
@export var zone_scene: PackedScene

@export_group("Anim nhân vật")
@export var ritual_start_anim: StringName = &"ult_hoa_ritual_start"
@export var ritual_anim: StringName = &"ult_hoa_ritual"
@export var raise_anim: StringName = &"ult_hoa_raise"
@export var hold_anim: StringName = &"ult_hoa_hold"
@export var hold_walk_anim: StringName = &"ult_hoa_hold_walk"
@export var throw_anim: StringName = &"ult_hoa_throw"
@export var exhausted_anim: StringName = &"exhausted"
## Tốc độ (m/s) trên mức này thì coi là đang đi (hold_walk / bỏ exhausted).
@export var walk_threshold := 0.3
## Cầu rời tay sau khi bấm ném bao lâu (giây). Khung buông của throw: 3 / 14 fps.
@export var throw_release_time := 0.2143

@export_group("VFX")
## HOA-07_frames.tres
@export var frames: SpriteFrames
@export var pixel_size := 0.03125
## particle_0.png của HOA-07 (tia lửa bắn ra từ cầu)
@export var spark_texture: Texture2D
## Tâm cầu lửa trên đầu người chơi (m, tính từ chân). 4.9: đáy cầu vừa chạm bàn tay đang giơ.
@export var orb_height := 4.9
## Hình orb_loop có bán kính 56 px = 1,75 m. Đổi để phóng to / thu nhỏ cầu.
@export var orb_scale := 1.0
## Đống lửa ôm chân người chơi lúc nghi thức / cầm cầu. Tắt: vòng lửa xoáy đã đủ.
@export var show_aura := false
## aura 64×80, chân (32, 70) → dịch hình lên 30 px.
@export var aura_offset := Vector2(0, 30)
## impact 224×224, mặt đất (112, 184) → dịch hình lên 72 px.
@export var impact_offset := Vector2(0, 72)
## impact vẽ cho vùng nổ khoảng 4,5 m; nổ to hơn thì phóng theo.
@export var impact_art_radius := 4.5
@export var impact_scale := 1.15
@export var exhausted_height := 3.0
@export var ember_count := 16
## Đặt vòng, cầu, đốm lửa theo chỗ chân nhân vật HIỆN trên màn hình thay vì gốc node player
## (Sprite3D của player được đẩy lên trước nên hai điểm này lệch nhau).
@export var follow_sprite_feet := true
## Hàng pixel của bàn chân trong ô sprite người chơi (ô 160, chân ở hàng 136).
@export var sprite_feet_row := 136.0

@export_group("Đèn")
@export var light_color := Color(1.0, 0.55, 0.2)
@export var light_range := 7.0
@export var light_energy := 3.0
@export var light_flare := 7.0

@export_group("Cảm giác đòn")
@export var flash_strength := 0.9
@export var hitstop_time := 0.2
@export var shake_strength := 0.6
@export var shake_duration := 0.45
@export var break_flash := 0.6
@export var break_hitstop := 0.12
@export var break_shake := 0.35

var _phase := Phase.IDLE
var _level := 1
var _orb: AnimatedSprite3D
var _light: OmniLight3D
var _circle: AnimatedSprite3D
var _aura: AnimatedSprite3D
var _indicator: SkillAimIndicator
var _broken := false
var _recast := false            # nhấn lại phím chiêu khi đang cầm cầu = ném
var _feet := Vector3.ZERO       # từ gốc player tới chỗ chân hiện trên màn hình (trên mặt đất)

# Anim nhân vật: một anim chạy một lần (_once_until), sau đó anim lặp theo _anim_mode.
var _anim_mode := AnimMode.NONE
var _once_until := 0.0
var _cur_loop: StringName = &""
var _exhaust_until := 0.0

## Đang dùng chiêu thì nhấn lại phím chiêu cuối: lúc cầm cầu là ném, lúc khác không làm gì.
func on_recast_pressed() -> bool:
	if _phase == Phase.HOLD:
		_recast = true
	return _phase != Phase.IDLE

## Anim do skill tự chạy theo pha (không vào state Cast, vì anim phủ chỉ hiện ở idle / walk).
func get_cast_anim() -> StringName:
	return &""

func _execute(level: int, _dir: Vector3, _target: Vector3) -> void:
	var d := data as HellfireSkillData
	if d == null:
		push_warning("%s: cần HellfireSkillData" % skill_id)
		return
	if _phase != Phase.IDLE:
		return
	_level = level
	_broken = false
	_recast = false
	_feet = _visual_feet_offset()
	await _ritual(d)
	if _phase != Phase.RITUAL:
		return                                   # bị hủy (chết) trong nghi thức
	await _hold(d)

# =================== 1. Nghi thức ===================

func _ritual(d: HellfireSkillData) -> void:
	_phase = Phase.RITUAL
	caster.lock_movement(d.ritual_time() + 0.1)
	_set_invulnerable(true)
	CutsceneDirector.hold_world(self)
	ScreenFX.dim_world(d.dim_amount, 0.2)
	_zoom(d.zoom_factor, 0.35)
	_anim_mode = AnimMode.RITUAL
	_play_once(ritual_start_anim)                # vào thế tấn → ritual lặp

	_circle = _spawn_circle()
	if show_aura:
		_aura = _attach(&"aura", aura_offset, -1.0)
	if not await _wait(d.ritual_draw):
		return

	var embers := _spawn_embers()
	if not await _wait(d.ritual_spark):
		return

	_anim_mode = AnimMode.HOLD
	_play_once(raise_anim)                       # đứng dậy, giơ tay đỡ cầu → hold lặp
	_orb = _spawn_orb(d)
	_gather(embers, d.ritual_gather)
	if not await _wait(d.ritual_gather):
		return

	if is_instance_valid(_orb):
		_orb.play(&"orb_loop")
		_orb.speed_scale = 1.0
	_tween_light(light_flare, d.ritual_flare * 0.5)
	if not await _wait(d.ritual_flare):
		return
	_tween_light(light_energy, d.ritual_out)

	ScreenFX.undim(d.ritual_out)
	CutsceneDirector.release_world(self)
	if not await _wait(d.ritual_out):
		return
	_set_invulnerable(false)

# =================== 2. Cầm cầu ===================

func _hold(d: HellfireSkillData) -> void:
	_phase = Phase.HOLD
	_recast = false
	var player := caster as PlayerCharacter
	if player:
		player.block_skills(HOLD_SRC)
		player.block_dash(HOLD_SRC, true)
		player.facing_locked = true
		if player.hurt_area and not player.hurt_area.hit_received.is_connected(_on_hit):
			player.hurt_area.hit_received.connect(_on_hit)
	if caster.stats:
		caster.stats.add_modifier(Constants.Stat.MOVE_SPEED, Constants.ModifierOp.MULTIPLY,
			d.hold_speed, HOLD_SRC)
	_show_indicator()

	var t := 0.0
	while _phase == Phase.HOLD:
		await get_tree().physics_frame
		if not _alive():
			_abort()
			return
		if _phase != Phase.HOLD:
			return                               # cầu vỡ (_on_hit) trong frame vừa rồi
		t += get_physics_process_delta_time()
		var aim := _aim()
		_update_indicator(aim)
		caster.change_direction(BaseCharacter.direction_to(caster.global_position, aim.target))
		if Input.is_action_just_pressed(&"attack") or _recast or t >= d.hold_time:
			_throw(d, aim.target)
			return

func _on_hit(_result: DamageResult, _dealt: float) -> void:
	if _phase == Phase.HOLD or _phase == Phase.THROW:
		_break(data as HellfireSkillData)

func _end_hold() -> void:
	var player := caster as PlayerCharacter
	if player:
		player.unblock_skills(HOLD_SRC)
		player.block_dash(HOLD_SRC, false)
		player.facing_locked = false
		if player.hurt_area and player.hurt_area.hit_received.is_connected(_on_hit):
			player.hurt_area.hit_received.disconnect(_on_hit)
	if is_instance_valid(caster) and caster.stats:
		caster.stats.remove_by_source(HOLD_SRC)
	_hide_indicator()
	if is_instance_valid(_aura):
		_aura.queue_free()
	_end_circle()

# =================== 3. Ném / vỡ ===================

## Lấy đà (anim throw), cầu rời tay ở throw_release_time rồi mới rơi.
func _throw(d: HellfireSkillData, target: Vector3) -> void:
	_phase = Phase.THROW
	_anim_mode = AnimMode.NONE
	var throw_len := _play_once(throw_anim)
	caster.lock_movement(maxf(throw_len, throw_release_time))
	if not await _wait(throw_release_time):
		return
	if _phase != Phase.THROW:
		return                                   # bị đánh lúc lấy đà: cầu đã vỡ
	_phase = Phase.FALL
	_end_hold()
	_after_release(d, d.get_exhausted_time(_level))
	await _fall(d, target)
	if not is_inside_tree():
		return
	_explode(d, target, false)

## Cầu lao thẳng từ trên đầu xuống điểm ngắm, nhanh dần (t²).
func _fall(d: HellfireSkillData, target: Vector3) -> void:
	if not is_instance_valid(_orb):
		return
	var from := _orb.global_position
	_orb.reparent(world())
	_orb.global_position = from
	var to := target + Vector3.UP * 0.5
	var t := 0.0
	while t < d.fall_time:
		await get_tree().physics_frame
		if not is_instance_valid(_orb):
			return
		t += get_physics_process_delta_time()
		var k := minf(t / d.fall_time, 1.0)
		_orb.global_position = from.lerp(to, k * k)
		_orb.scale = Vector3.ONE * orb_scale * (1.0 - 0.25 * k * k)

func _break(d: HellfireSkillData) -> void:
	_phase = Phase.FALL
	_broken = true
	_once_until = 0.0                            # bỏ anim ném đang chạy (Hurt sẽ đè lên)
	_end_hold()
	_after_release(d, d.break_exhausted)
	var pos := caster.global_position + _feet         # cầu vỡ ngay trên đầu nhân vật đang hiện
	if caster.health:
		caster.health.take_damage(caster.health.max_health * d.break_self_damage, caster)
	_explode(d, pos, true)

## Chung cho ném và vỡ: kiệt sức + hồi chiêu tính lại từ bây giờ.
func _after_release(d: HellfireSkillData, exhausted: float) -> void:
	var player := caster as PlayerCharacter
	if player and exhausted > 0.0:
		player.block_skills(EXHAUSTED_SRC, exhausted)
		_show_exhausted(exhausted)
		_anim_mode = AnimMode.EXHAUSTED          # chạy sau khi anim ném xong
		_exhaust_until = _now() + exhausted
	else:
		_anim_mode = AnimMode.NONE
	var sc := get_parent() as SkillCaster
	if sc:
		sc.start_cooldown(data.id, data.get_cooldown(_level))

func _explode(d: HellfireSkillData, center: Vector3, broken: bool) -> void:
	var r := d.get_radius(_level) * (d.break_radius_ratio if broken else 1.0)
	var power := data.get_power(_level) * (d.break_power_ratio if broken else 1.0)
	var stacks := d.break_burn_stacks if broken else d.get_burn_stacks(_level)

	# Hình trước, dừng hình sau: màn hình đứng đúng khung cầu vừa chạm đất
	if is_instance_valid(_orb):
		_orb.queue_free()
	_spawn_impact(center, r, broken)
	ScreenFX.flash(break_flash if broken else flash_strength)
	get_tree().call_group(Constants.Groups.CAMERA_RIG, &"shake",
		break_shake if broken else shake_strength, shake_duration)
	ScreenFX.hitstop(break_hitstop if broken else hitstop_time)

	var b := AreaBlast.new()
	b.source = caster
	b.skill_id = data.id
	b.element = data.element
	b.power = power
	b.radius = r
	b.secondary_ratio = 1.0                      # tối thượng: mọi quái trong vùng nhận đủ
	b.mask = caster.target_hurt_mask
	b.statuses = _burn_list(d.burn_status, stacks)
	b.knockback = data.get_knockback(_level)
	var hit_at := center + Vector3.UP * 0.5
	var targets := b.find_targets(caster, hit_at)
	b.detonate(caster, hit_at)

	_spawn_zone(d, center, r, d.break_crater_duration if broken else d.get_crater_duration(_level),
		true, Vector3.INF)
	if not broken:
		_spawn_pools(d, center)
	_zoom(1.0, 0.8)
	_phase = Phase.IDLE

	if not broken and d.burst_delay >= 0.0:
		await get_tree().create_timer(d.burst_delay, false).timeout
		for hurt in targets:
			if is_instance_valid(hurt) and hurt.health and not hurt.health.is_dead:
				BurnBurst.detonate(hurt, caster, data.id)

# =================== Anim nhân vật ===================

func _physics_process(_delta: float) -> void:
	if _anim_mode == AnimMode.NONE or not is_instance_valid(caster):
		return
	if _anim_mode == AnimMode.EXHAUSTED and _now() >= _exhaust_until:
		_anim_mode = AnimMode.NONE
		_set_loop(&"")
		return
	if _now() < _once_until:
		return                                   # anim một lần (vào thế / giơ tay / ném) đang chạy
	match _anim_mode:
		AnimMode.RITUAL:
			_set_loop(ritual_anim)
		AnimMode.HOLD:
			_set_loop(hold_walk_anim if _is_walking() and _has_anim(hold_walk_anim) else hold_anim)
		AnimMode.EXHAUSTED:
			_set_loop(&"" if _is_walking() else exhausted_anim)

## Chạy anim một lần; trả độ dài (giây). Xong thì _physics_process đặt anim lặp của _anim_mode.
func _play_once(anim: StringName) -> float:
	var t_len := _anim_len(anim)
	if t_len <= 0.0:
		return 0.0
	caster.play_overlay_animation(String(anim), t_len)
	_once_until = _now() + t_len
	_cur_loop = &""
	return t_len

## Đặt anim lặp. Chỉ gọi lại khi đổi anim hoặc anim phủ bị state khác (Hurt…) xóa mất,
## vì gọi lại cùng tên sẽ chạy lại từ khung 0. &"" = trả về anim thường của state.
func _set_loop(anim: StringName) -> void:
	if anim == &"":
		if _cur_loop != &"":
			caster.clear_overlay_animation()
			_cur_loop = &""
		return
	if anim == _cur_loop and caster.is_overlay_active():
		return
	if not _overlay_allowed():
		_cur_loop = &""                          # đang Hurt / Dash…: chờ quay lại idle / walk
		return
	caster.play_overlay_animation(String(anim), LOOP_SECONDS)
	_cur_loop = anim

func _stop_anims() -> void:
	_anim_mode = AnimMode.NONE
	_once_until = 0.0
	if is_instance_valid(caster) and (_cur_loop != &"" or caster.is_overlay_active()):
		caster.clear_overlay_animation()
	_cur_loop = &""

func _overlay_allowed() -> bool:
	return caster.has_method(&"_can_show_overlay") and caster._can_show_overlay()

func _is_walking() -> bool:
	var v: Vector3 = caster.velocity
	return Vector2(v.x, v.z).length() >= walk_threshold

func _has_anim(anim: StringName) -> bool:
	return _anim_len(anim) > 0.0

func _anim_len(anim: StringName) -> float:
	if anim == &"" or not is_instance_valid(caster):
		return 0.0
	return caster.get_animation_length(String(anim))

func _now() -> float:
	return Time.get_ticks_msec() / 1000.0

# =================== Vùng lửa ===================

func _spawn_zone(d: HellfireSkillData, pos: Vector3, r: float, time: float, crater: bool,
		from: Vector3) -> void:
	if zone_scene == null:
		return
	var setup := func(z: SkillEntity) -> void:
		var zone := z as HellfireZone
		if zone == null:
			return
		zone.radius = r
		zone.duration = time
		zone.burn_status = d.burn_status
		if crater:
			zone.dps = d.get_crater_dps(_level)
			zone.tick = d.crater_tick
			zone.burn_every = d.crater_burn_every
			zone.art_radius = 4.5
			zone.start_anim = &"crack_open"
			zone.loop_anim = &"crack_loop"
			zone.end_anim = &"crack_end"
			zone.flame_count = 12 if time > 2.5 else 5
		else:
			zone.dps = d.pool_dps
			zone.tick = d.pool_tick
			zone.burn_every = d.pool_burn_every
			zone.art_radius = 1.16
			zone.start_anim = &"pool_start"
			zone.loop_anim = &"pool_loop"
			zone.end_anim = &"pool_end"
			zone.flame_count = 2
			zone.launch_from = from
			zone.launch_time = randf_range(d.pool_fly_time.x, d.pool_fly_time.y)
	spawn_entity(zone_scene, pos, _level, Vector3.FORWARD, setup)

## Vũng lửa rải đều quanh tâm nổ, lệch góc và khoảng cách ngẫu nhiên.
func _spawn_pools(d: HellfireSkillData, center: Vector3) -> void:
	var n := d.get_pool_count(_level)
	var from := center + Vector3.UP * 0.8
	for i in n:
		var a := TAU * i / n + randf_range(-0.35, 0.35)
		var dist := randf_range(d.pool_distance.x, d.pool_distance.y)
		# Thả vũng xuống mặt đất thật chỗ nó rơi (vũng văng qua mép tầng thì rơi xuống tầng dưới)
		var pos := Ground.snap(caster, center + Vector3(cos(a), 0.0, sin(a)) * dist)
		_spawn_zone(d, pos, d.pool_radius, d.pool_duration, false, from)

# =================== VFX ===================

## Vòng nghi thức nằm phẳng dưới chân, đi theo người chơi: circle → circle_loop.
func _spawn_circle() -> AnimatedSprite3D:
	if frames == null or not frames.has_animation(&"circle"):
		return null
	var s := Vfx.make_sprite(frames, &"circle", pixel_size, Vector2.ZERO, false)
	s.axis = Vector3.AXIS_Y
	s.alpha_cut = SpriteBase3D.ALPHA_CUT_DISABLED
	s.render_priority = -1
	caster.add_child(s)
	s.position = _feet + Vector3.UP * 0.03
	s.play(&"circle")
	var to_loop := func() -> void:
		if is_instance_valid(s) and s.animation == &"circle":
			s.play(&"circle_loop")
	s.animation_finished.connect(to_loop, CONNECT_ONE_SHOT)
	return s

## Vòng co về tâm rồi tắt (circle_end), tách khỏi người chơi.
func _end_circle() -> void:
	if not is_instance_valid(_circle):
		return
	var s := _circle
	_circle = null
	var pos := s.global_position
	s.reparent(world())
	s.global_position = pos
	if frames.has_animation(&"circle_end"):
		s.play(&"circle_end")
		s.animation_finished.connect(s.queue_free)
	else:
		s.queue_free()

func _attach(anim: StringName, offset: Vector2, sorting := 0.0) -> AnimatedSprite3D:
	if frames == null or not frames.has_animation(anim):
		return null
	var s := Vfx.make_sprite(frames, anim, pixel_size, offset, true)
	s.sorting_offset = sorting
	caster.add_child(s)
	s.position = _feet
	s.play(anim)
	return s

## Đốm lửa bật lên rải quanh vòng nghi thức.
func _spawn_embers() -> Array[AnimatedSprite3D]:
	var out: Array[AnimatedSprite3D] = []
	if frames == null or not frames.has_animation(&"ember"):
		return out
	var c := caster.global_position + _feet
	for i in ember_count:
		var a := TAU * i / ember_count + randf_range(-0.15, 0.15)
		var r := randf_range(1.2, 3.6)
		var s := Vfx.spawn(world(), frames, &"ember", c + Vector3(cos(a) * r, randf_range(0.3, 1.2),
			sin(a) * r), pixel_size)
		s.scale = Vector3.ONE * 2.0
		s.frame = randi() % maxi(frames.get_frame_count(&"ember"), 1)
		out.append(s)
	return out

## Đốm lửa bay xoáy về cầu lửa trên đầu rồi biến mất.
func _gather(embers: Array[AnimatedSprite3D], time: float) -> void:
	var center := caster.global_position + _feet
	for e in embers:
		var start := e.global_position
		var a0 := atan2(start.z - center.z, start.x - center.x)
		var r0 := Vector2(start.x - center.x, start.z - center.z).length()
		var step := func(k: float) -> void:
			if not is_instance_valid(_orb) or not is_instance_valid(e):
				return
			var a := a0 + k * 3.0
			var r := r0 * (1.0 - k)
			var spiral := center + Vector3(cos(a) * r, lerpf(start.y - center.y, 0.0, k), sin(a) * r)
			e.global_position = spiral.lerp(_orb.global_position, k * k)
			e.scale = Vector3.ONE * 2.0 * (1.0 - 0.5 * k)
		var tw := e.create_tween()
		tw.tween_method(step, 0.0, 1.0, time * randf_range(0.7, 1.0))
		tw.tween_callback(e.queue_free)

## Cầu lửa trên đầu: orb_grow (kéo dài cho khớp ritual_gather), đèn cam, tia lửa bắn ra.
func _spawn_orb(d: HellfireSkillData) -> AnimatedSprite3D:
	if frames == null or not frames.has_animation(&"orb_grow"):
		return null
	var s := Vfx.make_sprite(frames, &"orb_grow", pixel_size, Vector2.ZERO, true)
	caster.add_child(s)
	s.position = _feet + Vector3.UP * orb_height
	s.scale = Vector3.ONE * orb_scale
	s.speed_scale = Vfx.anim_length(frames, &"orb_grow") / maxf(d.ritual_gather, 0.05)
	s.play(&"orb_grow")

	_light = OmniLight3D.new()
	_light.light_color = light_color
	_light.omni_range = light_range
	_light.light_energy = 0.0
	s.add_child(_light)
	_tween_light(light_energy, d.ritual_gather)

	if spark_texture:
		s.add_child(_make_sparks())
	return s

func _make_sparks() -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.amount = 48
	p.lifetime = 0.6
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE_SURFACE
	p.emission_sphere_radius = 1.5 * orb_scale
	p.direction = Vector3.UP
	p.spread = 180.0
	p.initial_velocity_min = 2.5
	p.initial_velocity_max = 6.0
	p.gravity = Vector3(0.0, -12.0, 0.0)
	p.scale_amount_min = 0.6
	p.scale_amount_max = 1.2
	var mesh := QuadMesh.new()
	mesh.size = Vector2(0.375, 0.375)
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = spark_texture
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	mesh.material = mat
	p.mesh = mesh
	return p

func _tween_light(energy: float, time: float) -> void:
	if not is_instance_valid(_light):
		return
	var tw := _light.create_tween()
	tw.tween_property(_light, "light_energy", energy, maxf(time, 0.01))

func _spawn_impact(center: Vector3, r: float, broken: bool) -> void:
	if frames == null:
		return
	if broken:
		if frames.has_animation(&"break"):
			Vfx.spawn_once(world(), frames, &"break", center + Vector3.UP * 1.3, pixel_size)
		return
	if frames.has_animation(&"impact"):
		var s := Vfx.spawn_once(world(), frames, &"impact", center, pixel_size, impact_offset)
		s.alpha_cut = SpriteBase3D.ALPHA_CUT_DISABLED   # giữ khói mờ
		s.scale = Vector3.ONE * impact_scale * r / maxf(impact_art_radius, 0.01)

func _show_exhausted(time: float) -> void:
	if frames == null or not frames.has_animation(&"exhausted"):
		return
	var s := _attach(&"exhausted", Vector2.ZERO)
	s.position = _feet + Vector3.UP * exhausted_height
	s.scale = Vector3.ONE * 1.5
	var remove := func() -> void:
		if is_instance_valid(s):
			s.queue_free()
	get_tree().create_timer(time, false).timeout.connect(remove)

## Điểm trên mặt đất mà camera thấy trùng với bàn chân trong sprite người chơi, tính từ gốc player.
## Sprite3D billboard: chân nằm dưới tâm hình theo trục "lên" của camera; chiếu điểm đó dọc
## hướng nhìn của camera xuống mặt đất. Không có Sprite3D / camera thì trả về 0.
func _visual_feet_offset() -> Vector3:
	if not follow_sprite_feet or not is_instance_valid(caster):
		return Vector3.ZERO
	var spr := caster.get_node_or_null(^"Sprite3D") as Sprite3D
	var cam := get_viewport().get_camera_3d()
	if spr == null or cam == null:
		return Vector3.ZERO
	var cell_h := 160.0
	if spr.texture:
		cell_h = spr.texture.get_height() / float(maxi(spr.vframes, 1))
	var below_px := sprite_feet_row - cell_h * 0.5 - spr.offset.y
	var cb := cam.global_transform.basis
	var feet := spr.global_position - cb.y.normalized() * below_px * spr.pixel_size
	var view := -cb.z.normalized()
	var ground_y := caster.global_position.y
	if absf(view.y) < 0.01:
		return Vector3.ZERO
	var hit := feet + view * ((ground_y - feet.y) / view.y)
	var off := hit - caster.global_position
	off.y = 0.0
	return off

# =================== Ngắm ===================

func _aim() -> SkillCaster.Aim:
	var sc := get_parent() as SkillCaster
	if sc:
		return sc.peek_aim(data)
	var a := SkillCaster.Aim.new()
	a.dir = caster.forward()
	a.target = caster.global_position + a.dir * data.target_range
	return a

func _show_indicator() -> void:
	var sc := get_parent() as SkillCaster
	if sc == null or sc.aim_indicator_scene == null:
		return
	_indicator = sc.aim_indicator_scene.instantiate() as SkillAimIndicator
	world().add_child(_indicator)
	_indicator.show_for(data, _level)

func _update_indicator(aim: SkillCaster.Aim) -> void:
	if is_instance_valid(_indicator):
		_indicator.update_aim(caster.global_position, aim.dir, aim.target)

func _hide_indicator() -> void:
	if is_instance_valid(_indicator):
		_indicator.queue_free()
	_indicator = null

# =================== Nội bộ ===================

func _zoom(factor: float, time: float) -> void:
	var z := get_tree().get_first_node_in_group(CameraZoom.GROUP) as CameraZoom
	if z:
		z.zoom(factor, time)

## Chờ seconds giây. false: người chơi chết / skill bị gỡ giữa chừng (đã dọn dẹp).
func _wait(seconds: float) -> bool:
	if seconds > 0.0:
		await get_tree().create_timer(seconds, false).timeout
	if _alive():
		return true
	_abort()
	return false

func _alive() -> bool:
	return is_inside_tree() and is_instance_valid(caster) \
		and not (caster.health and caster.health.is_dead)

## Hủy giữa chừng (người chơi chết): trả mọi thứ về như cũ, không nổ.
func _abort() -> void:
	if _phase == Phase.RITUAL:
		CutsceneDirector.release_world(self)
		ScreenFX.undim(0.2)
	if is_instance_valid(caster):
		_set_invulnerable(false)
		_end_hold()
	_stop_anims()
	_zoom(1.0, 0.4)
	for n in [_orb, _aura, _circle]:
		if is_instance_valid(n):
			n.queue_free()
	_phase = Phase.IDLE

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
