# res://scenes/skills/player/moc/skills/forest_burst_skill.gd
class_name ForestBurstSkill
extends SkillInstance

## MOC-09 Rừng Gai Trỗi Dậy (tối thượng). Năm pha:
##  1. Nghi thức (ritual_time): giữ thế giới, trời tối, camera zoom vào, người chơi bất tử, đứng yên.
##     Quỳ áp hai tay xuống đất (ult_moc_ritual_start → ult_moc_ritual). Linh thú hươu hiện sau lưng
##     rồi tan thành lá. Lúc hai tay chạm đất: ForestField mở, đất nứt, rễ quắn trồi.
##  2. Gồng: thế giới chạy lại. Giữ phím chiêu (ult_moc_gather): mức 1 → 2 → 3 theo charge_at,
##     vết nứt và vòng rễ lan theo bán kính, camera rung liên tục. Nhả phím, bị đánh trúng (trừ khi Vững)
##     hoặc giữ quá charge_max thì bùng ở mức đang có. Nhả phím trong lúc nghi thức: bùng ở mức 1.
##  3. Bùng: ult_moc_burst, ở khung 2 ForestField.burst(): rừng trồi, quái trúng đòn / choáng / văng.
##     Dừng hình, chớp sáng, rung theo mức. Camera lùi ra cho thấy cả khu rừng. Hồi chiêu tính từ đây.
##  4. Kiệt sức (exhausted_time, tính từ lúc bùng): khụy gối (ult_moc_exhausted), không đi / lướt /
##     dùng skill.
##  5. Đứng dậy (ult_moc_rise), đi lại được. Rừng vẫn còn tới hết zone_time.
## Số liệu: ForestBurstSkillData. Hình rừng / đòn / tường: ForestField.

const LOCK_SRC := &"moc09:lock"
const LOOP_SECONDS := 3600.0                    # anim lặp phủ: đặt dài, skill tự tắt

enum Phase { IDLE, RITUAL, CHARGE, BURST, EXHAUSTED, RISE }
enum AnimMode { NONE, RITUAL, CHARGE, EXHAUSTED }

## forest_field.tscn
@export var field_scene: PackedScene
## MOC-09_fx_frames.tres (linh thú, kiệt sức)
@export var fx_frames: SpriteFrames
@export var pixel_size := 0.025

@export_group("Anim nhân vật")
@export var ritual_start_anim: StringName = &"ult_moc_ritual_start"
@export var ritual_anim: StringName = &"ult_moc_ritual"
@export var gather_anim: StringName = &"ult_moc_gather"
@export var burst_anim: StringName = &"ult_moc_burst"
@export var exhausted_anim: StringName = &"ult_moc_exhausted"
@export var rise_anim: StringName = &"ult_moc_rise"

@export_group("Linh thú")
## Đặt sau người chơi (phía xa camera) chừng này mét, nâng lên chừng này mét.
@export var stag_back := 1.0
@export var stag_lift := 0.3
## stag 256×224, gốc (128, 220) → dịch hình lên 108 px.
@export var stag_offset := Vector2(0, 108)

@export_group("Tên chiêu")
## Hiện tên chiêu (UltTitle, kiểu Mộc: dải giữa phía trên) từ lúc vào nghi thức tới lúc rừng bùng.
@export var show_title := true
## Trống: lấy display_name của SkillData.
@export var title_text := ""
## Dòng chữ nhỏ phía trên tên chiêu (trống = không hiện).
@export var title_subtitle := ""
## Cỡ chữ (Viêm đế 160).
@export var title_size := 96
## Chữ còn ở lại thêm bao lâu (giây) sau khi rừng bùng.
@export var title_linger := 0.8

@export_group("Cảm giác")
@export var hands_down_shake := 0.12
@export var exhausted_height := 1.7
@export var exhausted_offset := Vector2(0, 10)

var _phase := Phase.IDLE
var _level := 1
var _charge := 1
var _held := 0.0
var _release_req := false
var _action: StringName = &""
var _feet := Vector3.ZERO
var _field: ForestField
var _stag: AnimatedSprite3D
var _exhaust_fx: AnimatedSprite3D
var _title: UltTitle

var _anim_mode := AnimMode.NONE
var _once_until := 0.0
var _cur_loop: StringName = &""

## Anim do skill tự chạy theo pha (anim phủ, như HOA-07), không vào state Cast.
func get_cast_anim() -> StringName:
	return &""

## Hồi chiêu tự đặt lúc rừng bùng.
func starts_cooldown_on_cast() -> bool:
	return false

## Đang dùng chiêu thì nhấn lại phím không làm gì (giữ phím đã đọc trong pha gồng).
func on_recast_pressed() -> bool:
	return _phase != Phase.IDLE

func _execute(level: int, _dir: Vector3, _target: Vector3) -> void:
	var d := data as ForestBurstSkillData
	if d == null:
		push_warning("%s: cần ForestBurstSkillData" % skill_id)
		return
	if _phase != Phase.IDLE:
		return
	_level = level
	_charge = 1
	_held = 0.0
	_release_req = false
	_action = _find_action()
	_feet = _visual_feet_offset()
	await _ritual(d)
	if _phase != Phase.RITUAL:
		return                                   # bị hủy (chết) trong nghi thức
	await _gather(d)
	if _phase != Phase.CHARGE:
		return
	await _burst(d)

# =================== 1. Nghi thức ===================

func _ritual(d: ForestBurstSkillData) -> void:
	_phase = Phase.RITUAL
	caster.stop_horizontal()
	caster.lock_movement(LOOP_SECONDS)          # mở khi đứng dậy (_finish)
	var player := caster as PlayerCharacter
	if player:
		player.block_skills(LOCK_SRC)
		player.block_dash(LOCK_SRC, true)
		player.facing_locked = true
	_set_invulnerable(true)
	CutsceneDirector.hold_world(self)
	ScreenFX.dim_world(d.dim_amount, 0.2)
	_zoom(d.zoom_ritual, 0.35)
	_anim_mode = AnimMode.RITUAL
	_play_once(ritual_start_anim)               # quỳ, áp hai tay → ritual lặp
	if show_title:
		var style := UltTitle.MOC_STYLE.duplicate()
		style.merge({title_size = title_size}, true)
		var name_text := title_text if title_text != "" else data.display_name
		_title = UltTitle.spawn(self, name_text, title_subtitle, 999.0, false, style)   # rút ở _burst / _abort

	var t := 0.0
	if not await _wait(d.stag_in_at - t):
		return
	t = d.stag_in_at
	_spawn_stag()
	if not await _wait(d.hands_down_time - t):
		return
	t = d.hands_down_time
	_field = spawn_entity(field_scene, caster.global_position + _feet, _level, caster.forward()) as ForestField
	if _field:
		_field.begin()
	AudioManager.play_at(&"MOC-09_tier", caster.global_position)     # tầng 1: hai tay chạm đất
	_shake(hands_down_shake, 0.25)
	if not await _wait(d.stag_out_at - t):
		return
	t = d.stag_out_at
	_end_stag()
	if not await _wait(d.ritual_time - t):
		return
	CutsceneDirector.release_world(self)
	ScreenFX.undim(0.25)
	_set_invulnerable(false)

# =================== 2. Gồng ===================

func _gather(d: ForestBurstSkillData) -> void:
	_phase = Phase.CHARGE
	_anim_mode = AnimMode.CHARGE
	_once_until = 0.0
	_charge = 1
	_held = 0.0
	if _field:
		_field.set_charge(1)
	var player := caster as PlayerCharacter
	if player and player.hurt_area and not player.hurt_area.hit_received.is_connected(_on_hit):
		player.hurt_area.hit_received.connect(_on_hit)
	var shake_left := 0.0
	while _phase == Phase.CHARGE:
		await get_tree().physics_frame
		if not _alive():
			_abort()
			return
		var dt := get_physics_process_delta_time()
		_held += dt
		var c := d.get_charge_level(_held)
		if c != _charge:
			_charge = c
			if _field:
				_field.set_charge(c)
			AudioManager.play_at(&"MOC-09_tier", caster.global_position)     # lên tầng 2 / 3
			_shake(ForestBurstSkillData.pick3(d.hold_shake, c) * 3.0, 0.25)
		shake_left -= dt
		if shake_left <= 0.0:
			shake_left = 0.1
			_shake(ForestBurstSkillData.pick3(d.hold_shake, _charge), 0.15)
		var full := _charge >= 3 and d.full_burst_delay >= 0.0 \
			and _held >= d.charge_at[d.charge_at.size() - 1] + d.full_burst_delay
		if _release_req or full or not _key_held(d) or _held >= d.charge_max:
			break
	if player and player.hurt_area and player.hurt_area.hit_received.is_connected(_on_hit):
		player.hurt_area.hit_received.disconnect(_on_hit)

## Bị đánh lúc gồng: nhả ở mức đang có (Vững trong Bãi Gai thì không bị ngắt).
func _on_hit(_result: DamageResult, _dealt: float) -> void:
	var player := caster as PlayerCharacter
	if player and player.is_steady():
		return
	if _phase == Phase.CHARGE:
		_release_req = true

## Phím chiêu còn giữ không. Không gắn vào ô (gọi bằng code): tự gồng tới mức 3.
func _key_held(d: ForestBurstSkillData) -> bool:
	if _action == &"" or not InputMap.has_action(_action):
		return _held < d.charge_at[d.charge_at.size() - 1] + 0.35
	return Input.is_action_pressed(_action)

func _find_action() -> StringName:
	var sc := get_parent() as SkillCaster
	if sc == null:
		return &""
	for i in sc.equipped.size():
		if sc.equipped[i] == self and i < sc.slot_actions.size():
			return sc.slot_actions[i]
	return &""

# =================== 3. Bùng ===================

func _burst(d: ForestBurstSkillData) -> void:
	_phase = Phase.BURST
	_anim_mode = AnimMode.EXHAUSTED              # chạy sau khi anim bùng xong
	_play_once(burst_anim)
	if not await _wait(d.burst_impact_time):
		return
	var c := _charge
	if _field:
		_field.burst(c)
		_field.faded.connect(_zoom.bind(1.0, 0.8))
	AudioManager.play_at(&"MOC-09_burst", caster.global_position)        # rừng bùng lên
	_dismiss_title(title_linger)
	ScreenFX.flash(ForestBurstSkillData.pick3(d.burst_flash, c))
	_shake(ForestBurstSkillData.pick3(d.burst_shake, c), 0.5)
	ScreenFX.hitstop(ForestBurstSkillData.pick3(d.hitstop, c))
	_zoom(d.zoom_forest, 0.9)
	var sc := get_parent() as SkillCaster
	if sc:
		sc.start_cooldown(data.id, data.get_cooldown(_level))

	# 4. Kiệt sức
	_phase = Phase.EXHAUSTED
	_show_exhausted()
	if not await _wait(d.get_exhausted_time(_level)):
		return
	# 5. Đứng dậy
	_phase = Phase.RISE
	_hide_exhausted()
	_anim_mode = AnimMode.NONE
	var rise_len := _play_once(rise_anim)
	if not await _wait(rise_len):
		return
	_finish()

func _finish() -> void:
	_stop_anims()
	_unlock()
	_phase = Phase.IDLE

func _unlock() -> void:
	if not is_instance_valid(caster):
		return
	caster.unlock_movement()
	var player := caster as PlayerCharacter
	if player:
		player.unblock_skills(LOCK_SRC)
		player.block_dash(LOCK_SRC, false)
		player.facing_locked = false

# =================== Anim nhân vật ===================

func _physics_process(_delta: float) -> void:
	if _anim_mode == AnimMode.NONE or not is_instance_valid(caster):
		return
	if _now() < _once_until:
		return                                   # anim một lần (quỳ / bùng / đứng dậy) đang chạy
	match _anim_mode:
		AnimMode.RITUAL:
			_set_loop(ritual_anim)
		AnimMode.CHARGE:
			_set_loop(gather_anim)
		AnimMode.EXHAUSTED:
			_set_loop(exhausted_anim)

## Chạy anim một lần; trả độ dài (giây). Xong thì _physics_process đặt anim lặp của _anim_mode.
func _play_once(anim: StringName) -> float:
	var t_len := _anim_len(anim)
	if t_len <= 0.0:
		return 0.0
	caster.play_overlay_animation(String(anim), t_len)
	_once_until = _now() + t_len
	_cur_loop = &""
	return t_len

## Đặt anim lặp. Chỉ gọi lại khi đổi anim hoặc anim phủ bị state khác (Hurt…) xóa mất.
func _set_loop(anim: StringName) -> void:
	if anim == _cur_loop and caster.is_overlay_active():
		return
	if not _overlay_allowed():
		_cur_loop = &""                          # đang Hurt…: chờ quay lại idle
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

func _anim_len(anim: StringName) -> float:
	if anim == &"" or not is_instance_valid(caster):
		return 0.0
	return caster.get_animation_length(String(anim))

# =================== Linh thú, kiệt sức ===================

## Linh thú hươu sau lưng người chơi (phía xa camera): stag_in → stag_loop.
func _spawn_stag() -> void:
	if fx_frames == null or not fx_frames.has_animation(&"stag_in"):
		return
	var cam := get_viewport().get_camera_3d()
	var away := -cam.global_basis.z if cam else Vector3.FORWARD
	away.y = 0.0
	away = away.normalized() if away.length() > 0.01 else Vector3.FORWARD
	_stag = Vfx.spawn(world(), fx_frames, &"stag_in",
		caster.global_position + _feet + away * stag_back + Vector3.UP * stag_lift, pixel_size, stag_offset)
	var s := _stag
	s.animation_finished.connect(func() -> void:
		if is_instance_valid(s) and s.animation == &"stag_in":
			s.play(&"stag_loop"))

## Linh thú tan thành lá rồi xóa.
func _end_stag() -> void:
	if not is_instance_valid(_stag):
		return
	var s := _stag
	_stag = null
	if fx_frames.has_animation(&"stag_out"):
		s.play(&"stag_out")
		s.animation_finished.connect(s.queue_free)
	else:
		s.queue_free()

func _show_exhausted() -> void:
	if fx_frames == null or not fx_frames.has_animation(&"exhausted"):
		return
	_exhaust_fx = Vfx.make_sprite(fx_frames, &"exhausted", pixel_size, exhausted_offset)
	caster.add_child(_exhaust_fx)
	_exhaust_fx.position = _feet + Vector3.UP * exhausted_height
	_exhaust_fx.play(&"exhausted")

func _hide_exhausted() -> void:
	if is_instance_valid(_exhaust_fx):
		_exhaust_fx.queue_free()
	_exhaust_fx = null

# =================== Nội bộ ===================

func _shake(strength: float, duration: float) -> void:
	get_tree().call_group(Constants.Groups.CAMERA_RIG, &"shake", strength, duration)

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

## Hủy giữa chừng (người chơi chết, skill bị gỡ): trả mọi thứ về như cũ.
func _abort() -> void:
	if _phase == Phase.IDLE:
		return
	if _phase == Phase.RITUAL:
		CutsceneDirector.release_world(self)
		ScreenFX.undim(0.2)
	if is_instance_valid(caster):
		_set_invulnerable(false)
		var player := caster as PlayerCharacter
		if player and player.hurt_area and player.hurt_area.hit_received.is_connected(_on_hit):
			player.hurt_area.hit_received.disconnect(_on_hit)
	_unlock()
	_stop_anims()
	_end_stag()
	_hide_exhausted()
	_dismiss_title(0.0)
	if is_instance_valid(_field) and (_phase == Phase.RITUAL or _phase == Phase.CHARGE):
		_field.abort()                           # chưa bùng: rễ chìm, vết nứt tắt
		_zoom(1.0, 0.4)
	_field = null
	_phase = Phase.IDLE

func _exit_tree() -> void:
	_abort()

## Rút tên chiêu sau delay giây (thời gian thật, không bị hitstop kéo dài).
func _dismiss_title(delay: float) -> void:
	var t := _title
	_title = null
	if not is_instance_valid(t):
		return
	if delay > 0.0:
		await t.get_tree().create_timer(delay, true, false, true).timeout
	if is_instance_valid(t):
		t.dismiss()

func _set_invulnerable(on: bool) -> void:
	var p := caster as PlayerCharacter
	if p == null:
		return
	if on:
		p.set_invulnerable(true)
	elif not p.is_invulnerable():                # đang bất tử do trúng đòn thì để vòng đó tự tắt
		p.set_invulnerable(false)

func _now() -> float:
	return Time.get_ticks_msec() / 1000.0
