class_name QueenBee
extends FlyingEnemy

## Mini-boss Ong chúa (Mộc Thành):
## - Xử lý chuyển Phase 2 cục bộ (AnimationLibrary phase1/phase2 + đồng bộ hit_flash shader).
## - Sang Phase 2: chờ chiêu chuyển GĐ "Tổ Vỡ" (transition_skill) rồi mới đổi sprite + bật aura QBEE-04.
## - Bộ chiêu v2.3 (QueenSkillBase): điều phối di chuyển lướt, ưu tiên Nội tại Lùi né khi
##   người chơi áp sát, quản lý ong triệu hồi (tự chết theo khi Ong chúa bị hạ).
## - Hỗ trợ cutscene mở màn và phát EventBus.boss_fight_started / boss_fight_ended cho Boss_Bar.

@export_group("Giai đoạn (Phase)")
## Tên AnimationLibrary ứng với từng phase (phase 0 = phần tử 0, phase 1 = phần tử 1…).
@export var phase_libraries: Array[StringName] = [&"phase1", &"phase2"]
## Các node AnimatedSprite3D dựng sẵn trong scene (QBEE-04_frames.tres), ẩn mặc định.
@export var aura_back: AnimatedSprite3D
@export var aura_front: AnimatedSprite3D
@export var enrage_burst: AnimatedSprite3D
@export var aura_back_anim := &"fx_phase2_aura_back"
@export var aura_front_anim := &"fx_phase2_aura_front"

@export_group("Chiêu thức")
## Skill Nội tại Lùi né: có trong tầm thì luôn được chọn trước mọi chiêu khác.
@export var evade_skill_id: StringName = &"QBEE-1E"
## Chuyển GĐ "Tổ Vỡ": QueenAttack cast khi vừa sang Phase 2 (không nằm trong danh sách đòn).
@export var transition_skill: SkillData

@export_group("Mở màn (Boss Intro)")
## Bật trên instance đặt trong phòng boss có Cutscene. Tắt khi test độc lập ngoài map.
@export var wait_for_intro := false
## Cờ WorldState đánh dấu cutscene mở màn đã chạy (cùng tên với flag của QuestZone).
## Nếu người chơi quay lại phòng sau khi đã xem cutscene mà chưa hạ boss, boss sẽ vào trận ngay.
@export var intro_done_flag := ""
## Animation phát hiện người chơi trên bục hoàng gia (vd. "summon" hoặc "enrage").
@export var intro_anim := "summon"
## Thời gian giữ tư thế phát hiện trước khi bay xuống đấu trường (giây).
@export var intro_anim_duration := 0.9
## Tốc độ bay từ bục hoàng gia xuống giữa đấu trường (m/s).
@export var intro_fly_speed := 11.0
## Giới hạn tối đa thời gian bay intro, tránh kẹt cutscene nếu vướng địa hình.
@export var intro_max_fly_time := 6.0
@export var intro_shake_strength := 0.35
@export var intro_shake_duration := 0.45
## Cutscene hạ gục Ong Chúa (ngã xuống + từ từ tan biến + mở cửa + thoại ngắn).
@export var death_cutscene: Cutscene
## Hàng rào cửa phòng Boss (dùng để khóa an toàn nếu tái đấu hoặc mở khi chết).
@export var arena_barrier: BossArenaBarrier

@export_group("Âm thanh")
## Tiếng kêu của Ong Chúa phát ngẫu nhiên trong lúc giao chiến (SoundLibrary id).
@export var screech_sound: StringName = &"queen_bee_screech"
## Khoảng nghỉ ngẫu nhiên giữa 2 lần kêu (giây).
@export var screech_interval_min := 5.0
@export var screech_interval_max := 10.0

const AURA_SHADER := preload("res://assets/shaders/enemy/aura_ground_lift.gdshader")

@onready var contact_hit_area: HitArea3D = get_node_or_null("Direction/HitArea3D") as HitArea3D
@onready var dash_hit_area: HitArea3D = get_node_or_null("Direction/DashHitArea3D") as HitArea3D

## SkillInstance của Ong chúa đang thực thi (nếu có); QueenAttack theo dõi và _on_died() hủy sạch.
var active_boss_skill: Node = null

var _boss_fight_active := false
var _intro_playing := false
var _intro_flying := false
var _intro_target := Vector3.ZERO
var _engage_on_unprotect := false
var _death_cinematic_active := false
var _custom_death_finished := false
var _blob_shadow: Node3D = null

var _forced_move_active := false
var _forced_velocity_xz := Vector2.ZERO
var _enrage_pending := false
## Phase đang hiển thị (sprite + aura). Tụt sau phase thật tới khi chiêu Tổ Vỡ đổi hình.
var _visual_phase := 0
var _summoned_bees: Array[Node] = []
## Lớp thêm của hào quang GĐ2 (tàn lửa bốc từ vòng + quầng cam quanh thân), tạo khi bật aura.
var _aura_extras: Array[Node] = []
## Tăng mỗi lần bắt đầu trận → vòng lặp tiếng kêu cũ tự dừng khi trận mới bắt đầu.
var _screech_gen := 0

func _ready() -> void:
	if data and data.defeat_flag != "" and WorldState.is_set(data.defeat_flag):
		set_contact_hit_enabled(false)
		set_physics_process(false)
		queue_free()
		return
	super._ready()
	phase_changed.connect(_on_phase_changed)
	alerted.connect(_on_alerted)
	_init_vfx()
	# Bóng đổ 3D của sprite in cả hình cánh → tắt, thay bằng bóng blob co theo độ bay.
	QueenFx.no_cast_shadow(sprite)
	_blob_shadow = QueenFx.blob_shadow(self, 1.5, true)
	if sprite:
		sprite.texture_changed.connect(_sync_hit_flash_texture)

	if wait_for_intro and intro_done_flag != "" and WorldState.is_set(intro_done_flag):
		wait_for_intro = false

	if wait_for_intro:
		is_hostile = false
		disable_check_player_in_sight()
		set_contact_hit_enabled(false)

	_sync_phase_visual()

func _exit_tree() -> void:
	cancel_active_skill()
	_end_boss_fight()

# =================== Animation đa Phase (cục bộ) ===================

## Ghi đè resolve_animation() của BaseCharacter để ghép tiền tố library theo phase hiện tại
## (vd. "phase1/idle_down", "phase2/move_left") mà không phải sửa BaseCharacter.
func resolve_animation(base: String, dir: String = direction) -> String:
	var lib := _current_phase_library()
	if lib == &"":
		return super.resolve_animation(base, dir)
	if anim_player == null or base == "":
		return ""
	var prefix := "%s/" % lib
	var dirs: Array = [dir]
	dirs.append_array(DIAGONAL_FALLBACK.get(dir, []))
	var tried := {}
	var b := base
	while b != "" and not tried.has(b):
		tried[b] = true
		for d in dirs:
			var n: String = "%s%s_%s" % [prefix, b, d]
			if anim_player.has_animation(n):
				return n
		var plain := "%s%s" % [prefix, b]
		if anim_player.has_animation(plain):
			return plain
		b = ANIM_FALLBACK.get(b, "")
	return super.resolve_animation(base, dir)

func _current_phase_library() -> StringName:
	if phase_libraries.is_empty():
		return &""
	return phase_libraries[clampi(mini(phase, _visual_phase), 0, phase_libraries.size() - 1)]

func _on_phase_changed(new_phase: int) -> void:
	if new_phase >= 1:
		_enrage_pending = true
		if active_boss_skill == null and fsm and fsm.states.has("attack") \
				and fsm.current_state != fsm.states.get("dead") \
				and fsm.current_state != fsm.states.get("attack"):
			fsm.change_state(fsm.states.attack)

## Như WoodStag._keep_shift_pending: tụt mốc máu đúng nhịp vừa đánh xong (đã hẹn về Chase) thì hẹn lại, kẻo ong chúa đuổi mãi
## mà không đánh, không vào giai đoạn 2.
func _physics_process(delta: float) -> void:
	super._physics_process(delta)
	if _enrage_pending and active_boss_skill == null and fsm and fsm.states.has("attack") \
			and not (health and health.is_dead) and fsm.get_pending_state() != fsm.states.attack:
		fsm.change_state(fsm.states.attack)

## Đổi sprite + bật aura theo phase thật (chiêu Tổ Vỡ gọi sau cú nổ).
func apply_phase_visual() -> void:
	if _visual_phase == phase:
		return
	_visual_phase = phase
	_sync_phase_visual()
	if phase >= 1:
		_activate_enrage_vfx()

## Lấy và xóa cờ chờ nhịp gầm chuyển Phase 2 (QueenAttack gọi).
func consume_enrage_pending() -> bool:
	if not _enrage_pending:
		return false
	_enrage_pending = false
	return true

## Ép AnimationPlayer phát đúng library của phase hiện tại và đồng bộ sprite_texture
## cho hit_flash.gdshader ngay lập tức.
func _sync_phase_visual() -> void:
	if anim_player == null:
		return
	var anim_name := get_animation_name()
	if anim_name == "":
		anim_name = resolve_animation(anim_idle)
	if anim_name == "":
		return
	var keep_pos := anim_player.is_playing()
	var pos := anim_player.current_animation_position if keep_pos else 0.0
	anim_player.play(anim_name)
	var anim := anim_player.get_animation(anim_name)
	if keep_pos and anim and anim.loop_mode != Animation.LOOP_NONE and anim.length > 0.0:
		anim_player.seek(fmod(pos, anim.length), true)
	else:
		anim_player.advance(0.0)
	_sync_hit_flash_texture()

## Shader phải đọc đúng ảnh đang hiện (mỗi giai đoạn một sheet, mỗi sheet hai ảnh) với đúng hàng bảng màu.
## Hàng lấy theo tên sheet, không theo phase: lúc vừa đổi giai đoạn, sheet cũ còn hiện thêm một nhịp.
func _sync_hit_flash_texture() -> void:
	if sprite == null:
		return
	var mat := sprite.material_override as ShaderMaterial
	if mat and sprite.texture:
		mat.set_shader_parameter("sprite_texture", sprite.texture)
		mat.set_shader_parameter("palette_row", 1 if "_phase2_" in sprite.texture.resource_path else 0)

# =================== Điều phối Skill, Di chuyển lướt & Triệu hồi ===================

## Chọn đòn theo trọng số như EnemyCharacter, nhưng Nội tại Lùi né (người chơi trong tầm) luôn thắng.
func pick_attack() -> EnemyAttack:
	if _enrage_pending:
		return null
	var evade := get_attack_by_skill_id(evade_skill_id)
	if evade and has_valid_target() and skill_caster and not is_stunned() 			and evade.allowed_in_phase(phase) and distance_to_target() <= evade.max_range 			and skill_caster.get_cooldown_left(evade.skill) <= 0.0:
		return evade
	return super.pick_attack()

func get_attack_by_skill_id(skill_id: StringName) -> EnemyAttack:
	if data == null:
		return null
	for a in data.attacks:
		if a and a.skill and a.skill.id == skill_id:
			return a
	return null

func set_forced_move(vel_xz: Vector2) -> void:
	_forced_move_active = true
	_forced_velocity_xz = vel_xz

func clear_forced_move() -> void:
	_forced_move_active = false
	_forced_velocity_xz = Vector2.ZERO
	stop_horizontal()
	_braking = true

func is_forced_moving() -> bool:
	return _forced_move_active

func cancel_active_skill() -> void:
	if active_boss_skill and is_instance_valid(active_boss_skill) \
			and active_boss_skill.has_method("cancel"):
		active_boss_skill.cancel()
	active_boss_skill = null
	clear_forced_move()

func set_contact_hit_enabled(enabled: bool) -> void:
	if contact_hit_area:
		contact_hit_area.set_deferred("monitoring", enabled)

func get_alive_summon_count() -> int:
	_prune_summons()
	return _summoned_bees.size()

## Ong do chiêu sinh ra (QueenSwarmBee hoặc quái đầy đủ): chết theo khi Ong chúa bị hạ / reset.
func register_summon(bee: Node) -> void:
	if bee == null or not is_instance_valid(bee):
		return
	_prune_summons()
	_summoned_bees.append(bee)
	var e := bee as EnemyCharacter
	if e and has_valid_target():
		e.alert(target)
	# Ong cũng dùng bóng blob thay bóng đổ 3D.
	var bee_sprite: Node = (bee as BaseCharacter).sprite if bee is BaseCharacter else bee.get(&"sprite")
	if bee_sprite:
		QueenFx.no_cast_shadow(bee_sprite)
		QueenFx.blob_shadow(bee, 0.45, true)

func _prune_summons() -> void:
	for i in range(_summoned_bees.size() - 1, -1, -1):
		var b := _summoned_bees[i]
		if not is_instance_valid(b) or b.is_queued_for_deletion():
			_summoned_bees.remove_at(i)
			continue
		var e := b as EnemyCharacter
		if e and e.health and e.health.is_dead:
			_summoned_bees.remove_at(i)

func _kill_all_summons() -> void:
	_prune_summons()
	for bee in _summoned_bees:
		var e := bee as EnemyCharacter
		if e and e.health:
			e.health.take_damage(e.health.max_health * 10.0, self)
		else:
			bee.queue_free()
	_summoned_bees.clear()

# =================== VFX Cuồng nộ (QBEE-04) ===================

func _init_vfx() -> void:
	if enrage_burst:
		enrage_burst.visible = false
		enrage_burst.stop()
		if not enrage_burst.animation_finished.is_connected(_on_enrage_burst_finished):
			enrage_burst.animation_finished.connect(_on_enrage_burst_finished)
	else:
		push_warning("%s: chưa gán enrage_burst (VfxFront/EnrageBurst)" % name)
	if aura_back:
		aura_back.visible = false
		aura_back.stop()
		_use_aura_shader(aura_back)
	else:
		push_warning("%s: chưa gán aura_back (VfxBack/AuraBack)" % name)
	if aura_front:
		aura_front.visible = false
		aura_front.stop()
		_use_aura_shader(aura_front)
	else:
		push_warning("%s: chưa gán aura_front (VfxFront/AuraFront)" % name)

## Vòng aura đứng dưới chân bị sàn che (nhất là trong hang): shader kéo độ sâu phần chân về phía camera.
func _use_aura_shader(s: AnimatedSprite3D) -> void:
	var mat := ShaderMaterial.new()
	mat.shader = AURA_SHADER
	mat.render_priority = s.render_priority
	s.material_override = mat
	# material_override không tự nhận texture của sprite: đồng bộ theo frame (AtlasTexture → atlas gốc, UV khớp).
	var sync := func() -> void:
		if s.sprite_frames and s.sprite_frames.has_animation(s.animation):
			mat.set_shader_parameter(&"sprite_texture", s.sprite_frames.get_frame_texture(s.animation, s.frame))
	s.frame_changed.connect(sync)
	s.animation_changed.connect(sync)
	sync.call()

func _activate_enrage_vfx() -> void:
	if enrage_burst:
		enrage_burst.visible = true
		enrage_burst.play(&"burst")
	if aura_back:
		aura_back.visible = true
		aura_back.play(aura_back_anim)
	if aura_front:
		aura_front.visible = true
		aura_front.play(aura_front_anim)
	_start_aura_extras()

## Tàn lửa p_ember bốc lên từ vòng (35 %/frame ≈ 21 hạt/s) + quầng cam p_glow_soft r 80 ± 6 px, a 0,2.
func _start_aura_extras() -> void:
	_stop_aura_extras()
	var ring := aura_back.global_position if aura_back else global_position
	var ember := QueenFx.burst(self, &"p_ember", ring, 21, 1.2, 1.0, 1.5, 1.5,
		Color(1.0, 0.6, 0.2), 15.0, Vector3.UP, false, 1.0, -1.0)
	if ember:
		ember.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING
		ember.emission_ring_axis = Vector3.UP
		ember.emission_ring_radius = 50.0 * QueenFx.PX
		ember.emission_ring_inner_radius = 39.0 * QueenFx.PX
		ember.emission_ring_height = 0.0
		ember.position = aura_back.position + aura_back.get_parent().position if aura_back else Vector3.ZERO
		_aura_extras.append(ember)
	var c := get_node_or_null(^"CenterPoint") as Node3D
	var glow := QueenFx.glow(self, &"p_glow_soft", c.global_position if c else global_position + Vector3.UP * 1.9,
		0.0, 80.0 / 32.0, Color(1.0, 0.5, 0.15, 0.2))
	if glow:
		glow.position = c.position if c else Vector3.UP * 1.9
		var tw := glow.create_tween().set_loops()
		tw.tween_property(glow, "scale", Vector3.ONE * 86.0 / 32.0, 0.66).set_trans(Tween.TRANS_SINE)
		tw.tween_property(glow, "scale", Vector3.ONE * 74.0 / 32.0, 0.66).set_trans(Tween.TRANS_SINE)
		_aura_extras.append(glow)

func _stop_aura_extras() -> void:
	for n in _aura_extras:
		if is_instance_valid(n):
			n.queue_free()
	_aura_extras.clear()

func _stop_enrage_vfx() -> void:
	if enrage_burst:
		enrage_burst.stop()
		enrage_burst.visible = false
	if aura_back:
		aura_back.stop()
		aura_back.visible = false
	if aura_front:
		aura_front.stop()
		aura_front.visible = false
	_stop_aura_extras()

func _on_enrage_burst_finished() -> void:
	if enrage_burst:
		enrage_burst.visible = false

# =================== Cutscene mở màn, Tái đấu & Hạ gục ===================

func is_boss_fight_active() -> bool:
	return _boss_fight_active

## Trong phòng Boss đã khóa, một khi trận đấu đang diễn ra thì Ong Chúa KHÔNG BAO GIỜ
## bỏ mục tiêu hay tự quay về bệ (chỉ kết thúc khi người chơi chết hoặc Ong Chúa bị hạ).
func has_lost_target() -> bool:
	if _boss_fight_active:
		return false
	return super.has_lost_target()

func is_too_far_from_home() -> bool:
	if _boss_fight_active:
		return false
	return super.is_too_far_from_home()

## Giữ Ong Chúa hoạt động mượt trong cutscene mở màn & hạ gục ngay cả khi world_mode = FREEZE.
func set_held(on: bool) -> void:
	if on and (_intro_playing or _death_cinematic_active):
		return
	super.set_held(on)

func _ensure_cinematic_active() -> void:
	if _held:
		super.set_held(false)
	_freeze_until = 0.0
	_refresh_process_mode()
	if anim_player:
		anim_player.process_mode = Node.PROCESS_MODE_PAUSABLE

func can_wander() -> bool:
	if wait_for_intro or _intro_playing or _death_cinematic_active:
		return false
	return super.can_wander()

## Nhịp 1 (mở màn): Ong Chúa quay về người chơi, gầm thị uy sức mạnh kèm sóng xung kích,
## hạt lửa mật ong, làm tối nền nhẹ và rung màn hình mạnh qua ScreenFX.
func play_intro_roar() -> void:
	if health and health.is_dead:
		return
	_intro_playing = true
	_ensure_cinematic_active()
	set_contact_hit_enabled(false)
	stop_horizontal()
	_face_player()

	if sprite:
		sprite.set_instance_shader_parameter(&"dim_exempt", 1.0)
	ScreenFX.dim_world(0.32, 0.25)

	play_anim("enrage")
	replay_animation()
	AudioManager.play_follow(&"queen_bee_roar", self)
	ScreenFX.shake(12.5)
	ScreenFX.rumble(6.5, 0.95)
	ScreenFX.flash(0.35, 0.35, Color(1.0, 0.72, 0.28))

	if enrage_burst:
		enrage_burst.visible = true
		enrage_burst.play(&"burst")
	var host := get_parent() if get_parent() else self
	var ground_pos := Vector3(global_position.x, _ground_y, global_position.z)
	QueenFx.ground(host, &"fx_hex_summon", ground_pos, 5.2, 1.5, 0.35)
	QueenFx.ground(host, &"fx_shockwave", ground_pos, 5.8, 0.0, 0.25)
	QueenFx.burst(host, &"p_ember", global_position + Vector3.UP * 1.6, 26, 4.5, 1.2, 1.2, 1.8, Color(1.0, 0.65, 0.2), 75.0)
	QueenFx.burst(host, &"p_spark_streak", global_position + Vector3.UP * 1.9, 14, 7.0, 0.55, -2.0, 1.4, Color(0.95, 0.52, 1.0), 85.0)

	await get_tree().create_timer(0.5, false).timeout
	if not is_instance_valid(self) or (health and health.is_dead):
		return
	QueenFx.ground(host, &"fx_shockwave", ground_pos, 8.2, 0.0, 0.25)
	ScreenFX.shake(8.0)

	await get_tree().create_timer(0.65, false).timeout

## Nhịp 2 (mở màn): Động tác giơ cánh triệu hồi để phong tỏa cửa phòng Boss.
func play_intro_seal_cast() -> void:
	if health and health.is_dead:
		return
	_ensure_cinematic_active()
	_face_player()
	play_anim("summon")
	replay_animation()
	ScreenFX.shake(5.0)
	var host := get_parent() if get_parent() else self
	QueenFx.once(host, &"fx_muzzle_poison", global_position + Vector3.UP * 2.0, 1.8, Color(1.0, 0.68, 0.35))
	QueenFx.burst(host, &"p_spark_streak", global_position + Vector3.UP * 2.1, 10, 6.0, 0.5, 0.0, 1.3, Color(1.0, 0.72, 0.24), 60.0)
	await get_tree().create_timer(0.5, false).timeout

## Nhịp 3 (mở màn): Bay lao từ bệ hoàng gia xuống landing_point (BossArenaCenter) + sóng đáp đất.
func play_intro_descend(landing_point: Node3D = null) -> void:
	if health and health.is_dead:
		return
	_intro_playing = true
	_ensure_cinematic_active()
	ScreenFX.undim(0.35)
	if sprite:
		sprite.set_instance_shader_parameter(&"dim_exempt", 0.0)

	if landing_point and is_instance_valid(landing_point):
		await _swoop_to_arena(landing_point.global_position, 1.1)
		if not is_instance_valid(self) or (health and health.is_dead):
			_intro_playing = false
			return

	_face_player()
	play_anim(anim_idle)
	await get_tree().create_timer(0.3, false).timeout
	_intro_playing = false

## Giữ tương thích nếu có BossIntroStep chế độ FULL.
func play_intro(landing_point: Node3D = null) -> void:
	await play_intro_roar()
	if not is_instance_valid(self) or (health and health.is_dead):
		_intro_playing = false
		return
	await play_intro_descend(landing_point)

## Lần đánh lại (sau khi người chơi chết & quay lại phòng Boss):
## Khóa cửa ngay lập tức, gầm ngắn, lao nhanh xuống giữa đấu trường và vào trận.
func play_quick_reengage(landing_point: Node3D = null, barrier: BossArenaBarrier = null) -> void:
	if health and health.is_dead or _boss_fight_active or _intro_playing:
		return
	var b := barrier if barrier else arena_barrier
	if b and is_instance_valid(b):
		b.seal(true)
	_intro_playing = true
	_ensure_cinematic_active()
	set_contact_hit_enabled(false)
	stop_horizontal()
	_face_player()
	play_anim("enrage")
	replay_animation()
	AudioManager.play_follow(&"queen_bee_roar", self)
	ScreenFX.shake(7.5)
	if enrage_burst:
		enrage_burst.visible = true
		enrage_burst.play(&"burst")

	await get_tree().create_timer(0.35, false).timeout
	if not is_instance_valid(self) or (health and health.is_dead):
		_intro_playing = false
		return
	if landing_point and is_instance_valid(landing_point):
		await _swoop_to_arena(landing_point.global_position, 0.75)
		if not is_instance_valid(self) or (health and health.is_dead):
			_intro_playing = false
			return
	_intro_playing = false
	start_boss_fight()

## Bay lướt cong mượt từ vị trí hiện tại (bệ cao) xuống mặt đấu trường + sóng chấn động đáp đất.
func _swoop_to_arena(dest: Vector3, duration: float) -> void:
	_intro_flying = true
	var start := global_position
	var end_pos := Vector3(dest.x, dest.y + hover_height, dest.z)
	var flat_dir := end_pos - start
	flat_dir.y = 0.0
	if flat_dir.length() > 0.05:
		face_direction(flat_dir.normalized())
	play_anim("dash")
	replay_animation()

	var tw := create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	tw.tween_method(func(t: float) -> void:
		if not is_instance_valid(self):
			return
		var p := start.lerp(end_pos, t)
		p.y += sin(t * PI) * 2.2
		global_position = p
	, 0.0, 1.0, maxf(duration, 0.25))
	await tw.finished

	_intro_flying = false
	if not is_instance_valid(self):
		return
	stop_horizontal()
	_braking = true
	_ground_y = dest.y
	home_position = end_pos

	var host := get_parent() if get_parent() else self
	QueenFx.ground(host, &"fx_shockwave", dest, 6.5, 0.0, 0.3)
	QueenFx.burst(host, &"p_ember", dest + Vector3.UP * 0.4, 20, 5.0, 0.9, -4.0, 1.5, Color(1.0, 0.7, 0.22), 70.0)
	ScreenFX.shake(8.5)
	AudioManager.play_at(&"player_land", dest)

## Mở trạng thái chiến đấu boss và hiện Boss_Bar.
## Nếu cutscene vẫn đang bảo vệ người chơi (đang lia camera về), boss sẽ đợi tới đúng lúc
## cutscene kết thúc để lao vào đuổi ngay lập tức.
func start_boss_fight() -> void:
	if health and health.is_dead:
		return
	wait_for_intro = false
	is_hostile = true
	enable_check_player_in_sight()
	_begin_boss_fight()

	if CutsceneDirector.is_player_protected():
		_engage_on_unprotect = true
	else:
		set_contact_hit_enabled(true)
		_engage_player_now()

func _update_movement(delta: float) -> void:
	if _intro_flying or _death_cinematic_active:
		velocity = Vector3.ZERO
		return
	if _forced_move_active and not (health and health.is_dead):
		_braking = false
		velocity.x = _forced_velocity_xz.x
		velocity.z = _forced_velocity_xz.y
	super._update_movement(delta)

func _on_player_protection_changed(on: bool) -> void:
	super._on_player_protection_changed(on)
	if not on and _engage_on_unprotect and not (health and health.is_dead):
		_engage_on_unprotect = false
		set_contact_hit_enabled(true)
		_engage_player_now()

func _on_alerted(new_target: Node3D) -> void:
	if new_target and new_target.is_in_group(Constants.Groups.PLAYER):
		if not _intro_playing:
			wait_for_intro = false
			enable_check_player_in_sight()
			set_contact_hit_enabled(true)
			if arena_barrier and is_instance_valid(arena_barrier) and not arena_barrier.is_sealed:
				arena_barrier.seal(true)
		_begin_boss_fight()

func reset_at_home() -> void:
	cancel_active_skill()
	_kill_all_summons()
	super.reset_at_home()
	_end_boss_fight()

func handles_custom_death() -> bool:
	return death_cutscene != null and is_instance_valid(death_cutscene)

## DeadState gọi thay cho đoạn chìm xuống đất mặc định khi có death_cutscene.
func start_custom_death() -> void:
	if _death_cinematic_active:
		return
	_death_cinematic_active = true
	_ensure_cinematic_active()
	stop_horizontal()
	velocity = Vector3.ZERO
	# Giữ anim trúng đòn trong lúc hitstop & lia camera (KHÔNG chạy death sớm để tránh lặp)
	play_anim("hurt")
	replay_animation()

	# Khoảnh khắc kết liễu: đóng băng ngắn + chớp sáng + tiếng gầm tắt dần
	ScreenFX.hitstop(0.15)
	ScreenFX.flash(0.75, 0.45, Color(1.0, 0.92, 0.72))
	ScreenFX.shake(11.0)
	var roar := AudioManager.play_at(&"queen_bee_roar", global_position)
	if roar:
		roar.pitch_scale = 0.78

	# Sau khi cutscene kết thúc (HUD hiện lại), hoàn tất bật cờ + thưởng XP + dọn node.
	if not EventBus.cutscene_ended.is_connected(_on_death_cutscene_ended):
		EventBus.cutscene_ended.connect(_on_death_cutscene_ended)
	CutsceneDirector.play(death_cutscene)

## BossDeathStep gọi trong QueenDeathCutScene:
## 1) Bay lảo đảo mất kiểm soát kéo dần về giữa đấu trường (BossArenaCenter) + tóe tàn lửa/nọc
## 2) Mất lực chạy anim death ĐÚNG 1 LẦN (không lặp) & rơi nặng nề xuống sàn kèm chấn động
## 3) Từ từ tan biến thành ánh sáng vàng-tím & luồng hạt bay lên không trung.
## Song song đó death_cam (QueenDeathCam) lượn cung nhẹ 32° & thu cận gọn trong lòng Phòng 4.
func play_death_cinematic(arena_center: Node3D = null, death_cam: PhantomCamera3D = null) -> void:
	_death_cinematic_active = true
	_ensure_cinematic_active()
	stop_horizontal()
	velocity = Vector3.ZERO
	_face_player()

	var host: Node = get_parent() if get_parent() else self
	var mat: ShaderMaterial = sprite.material_override as ShaderMaterial if sprite else null
	if sprite:
		sprite.set_instance_shader_parameter(&"dim_exempt", 1.0)
	ScreenFX.dim_world(0.3, 0.35)

	var base_sprite_pos := sprite.position if sprite else Vector3.ZERO
	var start_pos := global_position
	var center_pos: Vector3 = arena_center.global_position if (arena_center and is_instance_valid(arena_center)) \
		else Vector3(start_pos.x, _sample_floor_y(), start_pos.z)
	var dist_to_center := Vector2(center_pos.x - start_pos.x, center_pos.z - start_pos.z).length()
	var stagger_duration := clampf(1.35 + dist_to_center * 0.032, 1.4, 2.25)
	var air_start_y := maxf(start_pos.y, center_pos.y + 2.3)

	# Khởi chạy quỹ đạo camera giữa phòng (lượn cung 32° từ -16° → +16° + thu cận 17.5m → 13.5m)
	# hoàn toàn bên trong lòng Phòng 4 để tuyệt đối không bao giờ bị tường che.
	var cam_orbit_tw: Tween = null
	var cam_look_state := {"target": center_pos + Vector3(0.0, 2.2, 0.0)}
	if death_cam and is_instance_valid(death_cam):
		var total_cam_time := stagger_duration + 0.54 + 0.2 + 0.5 + 2.25 + 0.35
		cam_orbit_tw = death_cam.create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		cam_orbit_tw.tween_method(func(u: float) -> void:
			if not is_instance_valid(death_cam) or not is_instance_valid(self):
				return
			var angle := lerpf(deg_to_rad(-16.0), deg_to_rad(16.0), u)
			var radius := lerpf(17.5, 13.5, u)
			var height := lerpf(9.2, 6.2, u)
			var cam_pos := Vector3(
				center_pos.x + sin(angle) * radius,
				center_pos.y + height,
				center_pos.z + cos(angle) * radius
			)
			# Điểm nhìn bám mượt theo Ong Chúa nhưng kẹp nhẹ quanh tâm sân lúc boss còn xa rìa
			var desired_look := Vector3(
				clampf(global_position.x, center_pos.x - 9.0, center_pos.x + 9.0),
				maxf(global_position.y, center_pos.y) + lerpf(1.7, 1.25, u),
				clampf(global_position.z, center_pos.z - 9.0, center_pos.z + 9.0)
			)
			var cur_look: Vector3 = cam_look_state["target"]
			cur_look = cur_look.lerp(desired_look, 0.14)
			cam_look_state["target"] = cur_look
			death_cam.global_position = cam_pos
			if cam_pos.distance_squared_to(cur_look) > 0.01:
				death_cam.look_at(cur_look, Vector3.UP)
		, 0.0, 1.0, total_cam_time)

	# 1. Bay lảo đảo mất kiểm soát, kéo dần từ vị trí bị hạ về giữa đấu trường (thoát khỏi sát tường ngay đầu pha)
	var to_center_2d := Vector2(center_pos.x - start_pos.x, center_pos.z - start_pos.z)
	var perp_dir := Vector3(1.0, 0.0, 0.0)
	if to_center_2d.length() > 0.5:
		var fwd := to_center_2d.normalized()
		perp_dir = Vector3(-fwd.y, 0.0, fwd.x)

	var stagger_t := 0.0
	var spark_cd := 0.0
	var wing_sfx_cd := 0.15
	var prev_x := start_pos.x
	var using_hurt := true
	play_anim("hurt")

	while stagger_t < stagger_duration:
		if not is_instance_valid(self):
			return
		var dt := get_process_delta_time()
		stagger_t += dt
		spark_cd -= dt
		wing_sfx_cd -= dt
		var t := clampf(stagger_t / stagger_duration, 0.0, 1.0)
		# Ease-out: rời nhanh khỏi vách tường ở 0.25s đầu, rồi chậm dần & chao đảo khi tới giữa phòng
		var travel := 1.0 - pow(1.0 - t, 1.65)
		var sway_env := sin(t * PI)
		var sway_amp := lerpf(2.3, 1.6, clampf(dist_to_center / 24.0, 0.0, 1.0))
		var base_xz := Vector3(
			lerpf(start_pos.x, center_pos.x, travel),
			0.0,
			lerpf(start_pos.z, center_pos.z, travel)
		)
		var lateral := perp_dir * (sin(t * TAU * 1.5) * sway_amp * sway_env)
		var forward_wobble := Vector3(0.0, 0.0, sin(t * TAU * 0.85) * 0.85 * sway_env)
		var ny := lerpf(air_start_y, center_pos.y + 1.45, t) + sin(t * TAU * 3.2) * 0.34 * (1.0 - t * 0.35)
		global_position = Vector3(base_xz.x + lateral.x + forward_wobble.x, ny, base_xz.z + lateral.z + forward_wobble.z)

		# Nghiêng cánh chao đảo theo nhịp lảo đảo (shader billboard đọc instance uniform sprite_tilt)
		if sprite:
			sprite.position = base_sprite_pos + Vector3(randf_range(-0.06, 0.06), randf_range(-0.04, 0.04), 0.0)
			var tilt_deg := sin(t * TAU * 1.5 + 0.4) * 24.0 + cos(t * TAU * 4.2) * 5.5
			sprite.set_instance_shader_parameter(&"sprite_tilt", deg_to_rad(tilt_deg))

		# Đảo nhẹ hướng mặt & xen kẽ vỗ cánh hốt hoảng ("move") với giật đau ("hurt")
		var dx := global_position.x - prev_x
		prev_x = global_position.x
		if absf(dx) > 0.015:
			change_direction("down_right" if dx > 0.0 else "down_left")
		var want_hurt := (int(stagger_t * 5.5) % 3 == 0)
		if want_hurt != using_hurt:
			using_hurt = want_hurt
			play_anim("hurt" if using_hurt else anim_run)

		if mat:
			mat.set_shader_parameter(&"flash_color", Color(1.0, 0.78, 0.38))
			mat.set_shader_parameter(&"flash_amount", 0.45 if want_hurt else 0.08)

		if spark_cd <= 0.0:
			spark_cd = 0.13
			var col := Color(1.0, 0.72, 0.26) if randf() > 0.35 else Color(0.9, 0.5, 1.0)
			QueenFx.burst(host, &"p_ember", global_position + Vector3.UP * 1.6, 6, 3.2, 0.9, -1.5, 1.35, col, 75.0)
			if randf() > 0.45:
				QueenFx.burst(host, &"p_spark_streak", global_position + Vector3.UP * 1.7, 3, 4.5, 0.5, -2.0, 1.1, Color(1.0, 0.92, 0.6), 65.0)

		if wing_sfx_cd <= 0.0:
			wing_sfx_cd = 0.46
			AudioManager.play_at(&"moc_basic_whirl", global_position)

		await get_tree().process_frame

	if sprite:
		sprite.position = base_sprite_pos
	if mat:
		mat.set_shader_parameter(&"flash_amount", 0.0)

	# 2. Mất hết lực: khóa đúng hướng "down" & chạy animation death ĐÚNG 1 LẦN (không lặp) khi rơi xuống sàn giữa phòng
	direction = "down"
	_next_direction = "down"
	_played_direction = "down"
	current_animation = anim_die
	_next_animation = anim_die
	_force_replay = false

	var die_anim := resolve_animation(anim_die, "down")
	if anim_player and die_anim != "":
		var anim_res := anim_player.get_animation(die_anim)
		if anim_res:
			anim_res.loop_mode = Animation.LOOP_NONE
		anim_player.stop()
		anim_player.play(die_anim)
		anim_player.advance(0.0)
		_sync_hit_flash_texture()
	AudioManager.play_at(&"queen_insect_death", global_position)

	var floor_y := _sample_floor_y()
	var fall_end := Vector3(center_pos.x + (0.45 if prev_x >= center_pos.x else -0.45), floor_y + 0.02, center_pos.z + 0.35)
	var fall_tw := create_tween().set_parallel(true)
	fall_tw.tween_property(self, "global_position:x", fall_end.x, 0.54).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	fall_tw.tween_property(self, "global_position:z", fall_end.z, 0.54).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	fall_tw.tween_property(self, "global_position:y", fall_end.y, 0.54).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	if sprite:
		var start_tilt: float = float(sprite.get_instance_shader_parameter(&"sprite_tilt"))
		fall_tw.tween_method(func(v: float) -> void:
			if is_instance_valid(sprite):
				sprite.set_instance_shader_parameter(&"sprite_tilt", v)
		, start_tilt, 0.0, 0.45).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		fall_tw.tween_property(sprite, "position:y", base_sprite_pos.y - 0.35, 0.54).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	await fall_tw.finished
	if not is_instance_valid(self):
		return

	# Va chạm mặt sàn: sóng chấn động + bụi mật ong + rung màn hình
	var impact_pos := Vector3(global_position.x, floor_y, global_position.z)
	ScreenFX.shake(9.0)
	AudioManager.play_at(&"player_land", impact_pos)
	QueenFx.ground(host, &"fx_shockwave", impact_pos, 5.8, 0.0, 0.3)
	QueenFx.burst(host, &"p_ember", impact_pos + Vector3.UP * 0.35, 22, 4.6, 1.0, -3.5, 1.45, Color(1.0, 0.74, 0.32), 75.0)
	if sprite:
		var bounce_tw := create_tween()
		bounce_tw.tween_property(sprite, "position:y", base_sprite_pos.y - 0.2, 0.09).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		bounce_tw.tween_property(sprite, "position:y", base_sprite_pos.y - 0.35, 0.11).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		await bounce_tw.finished

	await get_tree().create_timer(0.5, false).timeout
	if not is_instance_valid(self):
		return

	# 3. Từ từ tan biến thành ánh sáng vàng-tím & luồng hạt bay lên không trung (~2.2s)
	if mat:
		mat.set_shader_parameter(&"dissolve_edge_color", Color(1.0, 0.74, 0.28, 1.0))
		mat.set_shader_parameter(&"dissolve_edge_width", 0.18)
	var glow := QueenFx.glow(host, &"p_glow_soft", impact_pos + Vector3.UP * 1.4, 2.3, 3.2, Color(1.0, 0.72, 0.28, 0.45))

	var dissolve_duration := 2.25
	var elapsed := 0.0
	var emit_cd := 0.0
	while elapsed < dissolve_duration:
		if not is_instance_valid(self):
			return
		var dt := get_process_delta_time()
		elapsed += dt
		emit_cd -= dt
		var t := clampf(elapsed / dissolve_duration, 0.0, 1.0)
		var eased := 0.5 - 0.5 * cos(t * PI)
		if mat:
			mat.set_shader_parameter(&"dissolve_amount", eased)
		if _blob_shadow and is_instance_valid(_blob_shadow):
			_blob_shadow.scale = Vector3.ONE * maxf(1.0 - eased, 0.001)
		if emit_cd <= 0.0 and t < 0.92:
			emit_cd = 0.16
			var origin := impact_pos + Vector3(randf_range(-1.1, 1.1), lerpf(0.3, 2.2, eased), randf_range(-0.6, 0.6))
			var col := Color(1.0, 0.78, 0.32) if randf() > 0.35 else Color(0.88, 0.52, 1.0)
			QueenFx.burst(host, &"p_ember", origin, 5, 1.6, 1.35, 1.8, 1.35, col, 35.0, Vector3.UP, false, 1.15)
			if randf() > 0.45:
				QueenFx.burst(host, &"p_spark_streak", origin, 3, 2.6, 0.85, 1.2, 1.1, Color(1.0, 0.94, 0.65), 30.0, Vector3.UP, false, 0.95)
		await get_tree().process_frame

	if mat:
		mat.set_shader_parameter(&"dissolve_amount", 1.0)
	if sprite:
		sprite.visible = false
		sprite.set_instance_shader_parameter(&"dim_exempt", 0.0)
	if _blob_shadow and is_instance_valid(_blob_shadow):
		_blob_shadow.visible = false
	if glow and is_instance_valid(glow):
		glow.queue_free()

	# Luồng hạt sáng cuối cùng vút lên nhẹ nhàng
	QueenFx.burst(host, &"p_ember", impact_pos + Vector3.UP * 1.2, 24, 2.8, 1.6, 2.0, 1.4, Color(1.0, 0.82, 0.42), 55.0, Vector3.UP, false, 1.2)
	ScreenFX.undim(0.5)
	await get_tree().create_timer(0.4, false).timeout
	if cam_orbit_tw and cam_orbit_tw.is_valid():
		cam_orbit_tw.kill()

func _on_death_cutscene_ended(cutscene: Cutscene) -> void:
	if cutscene != death_cutscene:
		return
	if EventBus.cutscene_ended.is_connected(_on_death_cutscene_ended):
		EventBus.cutscene_ended.disconnect(_on_death_cutscene_ended)
	# Đợi 1 frame sau khi CutsceneDirector bật lại HUD rồi mới phát cờ hoàn thành nhiệm vụ & thưởng
	_finish_custom_death.call_deferred()

func _finish_custom_death() -> void:
	if _custom_death_finished:
		return
	_custom_death_finished = true
	_death_cinematic_active = false
	if arena_barrier and is_instance_valid(arena_barrier) and arena_barrier.is_sealed:
		arena_barrier.unseal(false)
	if data and data.defeat_flag != "":
		WorldState.set_flag(data.defeat_flag, true)
	if data and data.xp > 0:
		EventBus.xp_granted.emit(data.xp, self)
	EventBus.entity_died.emit(self, null)
	PoolManager.release(self)

func _sample_floor_y() -> float:
	if down_ray:
		down_ray.force_raycast_update()
		if down_ray.is_colliding():
			return down_ray.get_collision_point().y
	return _ground_y

func _on_died() -> void:
	# Có cutscene hạ gục thì tiếng chết phát lúc chạy anim death trong cutscene (play_death_cinematic).
	if not handles_custom_death():
		AudioManager.play_at(&"queen_insect_death", global_position)
	_intro_flying = false
	_intro_playing = false
	_engage_on_unprotect = false
	_enrage_pending = false
	cancel_active_skill()
	set_contact_hit_enabled(false)
	_stop_enrage_vfx()
	_kill_all_summons()
	_end_boss_fight()
	super._on_died()

# =================== Nội bộ ===================

func _begin_boss_fight() -> void:
	if _boss_fight_active:
		return
	_boss_fight_active = true
	EventBus.boss_fight_started.emit(self)
	_screech_loop()

func _end_boss_fight() -> void:
	if not _boss_fight_active:
		return
	_boss_fight_active = false
	EventBus.boss_fight_ended.emit(self)

## Trong lúc giao chiến: thỉnh thoảng kêu một tiếng (ngẫu nhiên). Bỏ qua khi bị giữ (cutscene / hội thoại).
func _screech_loop() -> void:
	if screech_sound == &"":
		return
	_screech_gen += 1
	var gen := _screech_gen
	while true:
		var wait := randf_range(screech_interval_min, maxf(screech_interval_min, screech_interval_max))
		await get_tree().create_timer(wait, false).timeout
		if gen != _screech_gen or not is_inside_tree() or not _boss_fight_active:
			return
		if health and health.is_dead:
			return
		if _held or _intro_playing or _death_cinematic_active or CutsceneDirector.is_playing():
			continue
		AudioManager.play_follow(screech_sound, self)

func _engage_player_now() -> void:
	if is_targeting_player() or not can_target_player():
		return
	var player := get_tree().get_first_node_in_group(Constants.Groups.PLAYER) as Node3D
	if player and is_instance_valid(player):
		target = player

func _face_player() -> void:
	var player := get_tree().get_first_node_in_group(Constants.Groups.PLAYER) as Node3D
	if player and is_instance_valid(player):
		var to := player.global_position - global_position
		to.y = 0.0
		if to.length() > 0.01:
			face_direction(to.normalized())
			return
	change_direction("down")

func _shake_camera(strength: float, duration: float) -> void:
	if strength > 0.0 and duration > 0.0:
		ScreenFX.shake(clampf(strength * 20.0, 4.0, 14.0))
		if duration > 0.35:
			ScreenFX.rumble(clampf(strength * 12.0, 3.0, 8.0), duration)
