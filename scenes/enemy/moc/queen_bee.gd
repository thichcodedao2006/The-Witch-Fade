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

var _forced_move_active := false
var _forced_velocity_xz := Vector2.ZERO
var _enrage_pending := false
## Phase đang hiển thị (sprite + aura). Tụt sau phase thật tới khi chiêu Tổ Vỡ đổi hình.
var _visual_phase := 0
var _summoned_bees: Array[Node] = []
## Lớp thêm của hào quang GĐ2 (tàn lửa bốc từ vòng + quầng cam quanh thân), tạo khi bật aura.
var _aura_extras: Array[Node] = []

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
	QueenFx.blob_shadow(self, 1.5, true)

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
	var pos := anim_player.current_animation_position
	anim_player.play(anim_name)
	var anim := anim_player.get_animation(anim_name)
	if keep_pos and anim and anim.loop_mode != Animation.LOOP_NONE and anim.length > 0.0:
		anim_player.seek(fmod(pos, anim.length), true)
	else:
		anim_player.advance(0.0)
	_sync_hit_flash_texture()

func _sync_hit_flash_texture() -> void:
	if sprite == null:
		return
	var mat := sprite.material_override as ShaderMaterial
	if mat and sprite.texture:
		mat.set_shader_parameter("sprite_texture", sprite.texture)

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

# =================== Cutscene mở màn & Trận boss ===================

func can_wander() -> bool:
	if wait_for_intro or _intro_playing:
		return false
	return super.can_wander()

## CutsceneStep gọi: Ong chúa quay mặt về người chơi, chạy hoạt ảnh phát hiện + rung camera,
## rồi bay xuống landing_point (nếu có) và cập nhật home_position tại giữa đấu trường.
func play_intro(landing_point: Node3D = null) -> void:
	if health and health.is_dead:
		return
	_intro_playing = true
	set_contact_hit_enabled(false)
	stop_horizontal()

	_face_player()
	if intro_anim != "":
		play_anim(intro_anim)
		replay_animation()
	_shake_camera(intro_shake_strength, intro_shake_duration)
	AudioManager.play_follow(&"queen_bee_roar", self)

	if intro_anim_duration > 0.0:
		await get_tree().create_timer(intro_anim_duration, false).timeout
		if not is_instance_valid(self) or (health and health.is_dead):
			_intro_playing = false
			return

	if landing_point and is_instance_valid(landing_point):
		_intro_target = landing_point.global_position
		_intro_flying = true
		play_anim(anim_run)
		var elapsed := 0.0
		while _intro_flying and elapsed < intro_max_fly_time:
			await get_tree().physics_frame
			if not is_instance_valid(self) or (health and health.is_dead):
				_intro_flying = false
				_intro_playing = false
				return
			elapsed += get_physics_process_delta_time()
		_intro_flying = false
		stop_horizontal()
		_braking = true
		home_position = global_position

	_face_player()
	play_anim(anim_idle)
	_intro_playing = false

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
	if _intro_flying and not (health and health.is_dead):
		_braking = false
		var to := _intro_target - global_position
		to.y = 0.0
		if to.length() <= 0.6:
			_intro_flying = false
			stop_horizontal()
			_braking = true
		else:
			var dir := to.normalized()
			velocity.x = dir.x * intro_fly_speed
			velocity.z = dir.z * intro_fly_speed
			face_direction(dir)
	elif _forced_move_active and not (health and health.is_dead):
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
		_begin_boss_fight()

func reset_at_home() -> void:
	cancel_active_skill()
	_kill_all_summons()
	super.reset_at_home()
	_end_boss_fight()

func _on_died() -> void:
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

func _end_boss_fight() -> void:
	if not _boss_fight_active:
		return
	_boss_fight_active = false
	EventBus.boss_fight_ended.emit(self)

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
		get_tree().call_group(Constants.Groups.CAMERA_RIG, &"shake", strength, duration)
