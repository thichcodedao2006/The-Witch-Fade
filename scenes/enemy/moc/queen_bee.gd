class_name QueenBee
extends FlyingEnemy

## Mini-boss Ong chúa (Mộc Thành):
## - Xử lý chuyển Phase 2 cục bộ (AnimationLibrary phase1/phase2 + đồng bộ hit_flash shader).
## - Bật VFX Cuồng nộ (QBEE-04: burst + aura_back/aura_front) khi sang Phase 2, ẩn khi chết.
## - Tắt sát thương chạm thân (Direction/HitArea3D) lúc chờ intro và khi chết.
## - Hỗ trợ cutscene mở màn: quay về người chơi → gầm/gọi + rung camera → bay xuống sân → vào trận.
## - Phát EventBus.boss_fight_started / boss_fight_ended để HUD tự điều khiển Boss_Bar.

@export_group("Giai đoạn (Phase)")
## Tên AnimationLibrary ứng với từng phase (phase 0 = phần tử 0, phase 1 = phần tử 1…).
@export var phase_libraries: Array[StringName] = [&"phase1", &"phase2"]
## Các node AnimatedSprite3D dựng sẵn trong scene (QBEE-04_frames.tres), ẩn mặc định.
@export var aura_back: AnimatedSprite3D
@export var aura_front: AnimatedSprite3D
@export var enrage_burst: AnimatedSprite3D
@export var phase2_shake_strength := 0.3
@export var phase2_shake_duration := 0.35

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

@onready var contact_hit_area: HitArea3D = get_node_or_null("Direction/HitArea3D") as HitArea3D

var _boss_fight_active := false
var _intro_playing := false
var _intro_flying := false
var _intro_target := Vector3.ZERO
var _engage_on_unprotect := false

func _ready() -> void:
	if data and data.defeat_flag != "" and WorldState.is_set(data.defeat_flag):
		_set_contact_hit_enabled(false)
		set_physics_process(false)
		queue_free()
		return
	super._ready()
	phase_changed.connect(_on_phase_changed)
	alerted.connect(_on_alerted)
	_init_vfx()

	if wait_for_intro and intro_done_flag != "" and WorldState.is_set(intro_done_flag):
		wait_for_intro = false

	if wait_for_intro:
		is_hostile = false
		disable_check_player_in_sight()
		_set_contact_hit_enabled(false)

	_sync_phase_visual()

func _exit_tree() -> void:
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
	return phase_libraries[clampi(phase, 0, phase_libraries.size() - 1)]

func _on_phase_changed(new_phase: int) -> void:
	_sync_phase_visual()
	if new_phase >= 1:
		_activate_enrage_vfx()
		_shake_camera(phase2_shake_strength, phase2_shake_duration)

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
	else:
		push_warning("%s: chưa gán aura_back (VfxBack/AuraBack)" % name)
	if aura_front:
		aura_front.visible = false
		aura_front.stop()
	else:
		push_warning("%s: chưa gán aura_front (VfxFront/AuraFront)" % name)

func _activate_enrage_vfx() -> void:
	if enrage_burst:
		enrage_burst.visible = true
		enrage_burst.play(&"burst")
	if aura_back:
		aura_back.visible = true
		aura_back.play(&"aura_back")
	if aura_front:
		aura_front.visible = true
		aura_front.play(&"aura_front")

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
	_set_contact_hit_enabled(false)
	stop_horizontal()

	_face_player()
	if intro_anim != "":
		play_anim(intro_anim)
		replay_animation()
	_shake_camera(intro_shake_strength, intro_shake_duration)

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
		_set_contact_hit_enabled(true)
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
	super._update_movement(delta)

func _on_player_protection_changed(on: bool) -> void:
	super._on_player_protection_changed(on)
	if not on and _engage_on_unprotect and not (health and health.is_dead):
		_engage_on_unprotect = false
		_set_contact_hit_enabled(true)
		_engage_player_now()

func _on_alerted(new_target: Node3D) -> void:
	if new_target and new_target.is_in_group(Constants.Groups.PLAYER):
		if not _intro_playing:
			wait_for_intro = false
			enable_check_player_in_sight()
			_set_contact_hit_enabled(true)
		_begin_boss_fight()

func reset_at_home() -> void:
	super.reset_at_home()
	_end_boss_fight()

func _on_died() -> void:
	_intro_flying = false
	_intro_playing = false
	_engage_on_unprotect = false
	_set_contact_hit_enabled(false)
	_stop_enrage_vfx()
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

func _set_contact_hit_enabled(enabled: bool) -> void:
	if contact_hit_area:
		contact_hit_area.set_deferred("monitoring", enabled)

func _shake_camera(strength: float, duration: float) -> void:
	if strength > 0.0 and duration > 0.0:
		get_tree().call_group(Constants.Groups.CAMERA_RIG, &"shake", strength, duration)
