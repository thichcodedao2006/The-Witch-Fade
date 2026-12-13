class_name FlamethrowerSkill
extends SkillInstance

## HOA-01 Phóng Hỏa: giữ phím → nón ngắm; thả phím → gồng windup giây → phun lửa duration giây.
## Vừa đi vừa phun (chậm theo move_speed_mult). Luồng lửa xoay chậm theo con trỏ (turn_speed_deg), thân quay theo 8 hướng.
## Dùng skill khác, đánh thường, lướt, chết, bị khóa điều khiển, bị đánh (Hurt) hoặc rơi (Fall)
## → lửa tắt và tắt tiếng (đang gồng thì hủy đòn và trả hồi chiêu).
## Hồi chiêu đặt một lần lúc bấm (windup + duration + cooldown) và cứ thế đếm lùi,
## lửa tắt sớm cũng không đặt lại.
## Animation: channel_start_anim (một lần) → channel_anim khi đứng / channel_walk_anim khi đi.

@export var stream_scene: PackedScene
## Gồng trước khi lửa ra (giây). Nên gần độ dài channel_start (4 khung / 14 fps ≈ 0,29 s).
@export var windup := 0.25
## Animation mở đầu (chạy một lần). Để trống: vào thẳng channel_anim.
@export var channel_start_anim: StringName = &"channel_start"
## Animation lặp khi phun và đứng yên.
@export var channel_anim: StringName = &"channel_loop"
## Animation lặp khi phun và đang đi. Để trống hoặc chưa có trong library: dùng channel_anim.
@export var channel_walk_anim: StringName = &"channel_walk"
## Tốc độ ngang (m/s) trở lên thì coi là đang đi.
@export var walk_threshold := 0.3
## Người dùng vào một trong các state này (tên node trong States, viết thường) thì ngắt chiêu.
@export var interrupt_states: Array[StringName] = [&"hurt", &"fall", &"dead"]

var _stream: Flamethrower
var _channeling := false
var _winding := false
var _clear_anim := true
var _level := 1
var _sc: SkillCaster
var _anim_token := 0          # tăng mỗi lần phun / ngắt: lệnh chờ cũ tự bỏ qua
var _loop_phase := false      # đã qua channel_start, đang chạy loop / walk
var _loop_anim := &""         # anim lặp đang phát
var _channel_end := 0.0       # thời điểm (giây) lửa tắt theo lịch

func _ready() -> void:
	super._ready()
	_sc = get_parent() as SkillCaster
	if _sc:
		_sc.skill_cast.connect(_on_any_skill_cast)
	if caster:
		# Lấy node trực tiếp: @onready của Player có thể chưa chạy lúc này.
		var dash := caster.get_node_or_null("Dash") as DashComponent
		if dash:
			dash.dash_started.connect(_on_dash_started)
		var hp := caster.get_node_or_null("HealthComponent") as HealthComponent
		if hp:
			hp.died.connect(stop_channel)

func _exit_tree() -> void:
	stop_channel()

# ---------- Player / SkillCaster đọc ----------

func roots_caster() -> bool:
	return false

func get_cast_anim() -> StringName:
	return &""                 # tự chạy animation phủ trong _execute (nếu có)

func get_cooldown_delay() -> float:
	# Không cho dùng lại trong lúc gồng + phun; khi lửa tắt sẽ đặt lại hồi chiêu thật.
	var d := data as FlamethrowerSkillData
	return (windup + d.duration) if d else 0.0

func is_channeling() -> bool:
	return _channeling or _winding

# ---------- Thi triển ----------

func _execute(level: int, dir: Vector3, _target: Vector3) -> void:
	var d := data as FlamethrowerSkillData
	if d == null:
		push_warning("%s: cần FlamethrowerSkillData" % skill_id)
		return
	stop_channel()
	_level = level
	_anim_token += 1
	var token := _anim_token
	_clear_anim = true
	_loop_phase = false
	_loop_anim = &""
	# SkillCaster đã quay mặt theo dir trước khi gọi execute().
	_set_facing_locked(true)
	if caster.stats and d.move_speed_mult < 1.0:
		caster.stats.add_modifier(Constants.Stat.MOVE_SPEED, Constants.ModifierOp.MULTIPLY,
			d.move_speed_mult, _slow_source(), windup + d.duration + 0.5)
	var start_len := _anim_len(channel_start_anim)
	if start_len > 0.0:
		caster.play_overlay_animation(String(channel_start_anim), maxf(start_len, windup))

	if windup > 0.0:
		_winding = true
		await get_tree().create_timer(windup, false).timeout
		_winding = false
		if token != _anim_token or not is_instance_valid(caster):
			return                                  # bị ngắt trong lúc gồng (_cancel_windup đã dọn)

	_stream = spawn_entity(stream_scene, caster.global_position, level, dir,
		_configure_stream.bind(d, level)) as Flamethrower
	if _stream == null:
		_end_effects()
		return
	_channeling = true
	_channel_end = _now() + d.duration
	_stream.finished.connect(_on_stream_ended)
	_stream.tree_exiting.connect(_on_stream_ended)

	# channel_start còn dư sau windup thì chạy nốt rồi mới vào loop.
	var rest := start_len - windup
	if rest > 0.0:
		await get_tree().create_timer(rest, false).timeout
		if token != _anim_token or not _channeling or not is_instance_valid(caster):
			return
	_loop_phase = true
	_update_loop_anim()

func _configure_stream(e: SkillEntity, d: FlamethrowerSkillData, level: int) -> void:
	var f := e as Flamethrower
	if f == null:
		return
	f.tick_count = maxi(d.get_tick_count(level), 1)
	f.tick_interval = d.duration / f.tick_count
	f.power = data.get_power(level)
	f.reach = d.get_cone_range(level)
	f.half_angle = deg_to_rad(d.get_cone_angle(level) * 0.5)
	f.burn_list = _burn_list(d.burn_status, d.burn_per_tick)
	f.cast_point = data.cast_point
	f.turn_speed = deg_to_rad(d.turn_speed_deg)

func _physics_process(_delta: float) -> void:
	if not (_channeling or _winding):
		return
	if _sc and not _sc.input_enabled:           # hội thoại / cutscene
		stop_channel()
		return
	if _caster_interrupted():                   # bị đánh (Hurt), rơi (Fall), chết
		stop_channel()
		return
	if _channeling:
		_steer_stream()
		if _loop_phase:
			_update_loop_anim()

## Người dùng đang ở state ngắt chiêu (interrupt_states) không.
func _caster_interrupted() -> bool:
	if not is_instance_valid(caster):
		return true
	var fsm: FSM = caster.get(&"fsm") as FSM
	if fsm == null or fsm.current_state == null:
		return false
	return interrupt_states.has(StringName(String(fsm.current_state.name).to_lower()))

## Đứng → channel_anim, đi → channel_walk_anim. Chỉ gọi lại khi đổi để không chạy lại từ đầu.
func _update_loop_anim() -> void:
	if not is_instance_valid(caster):
		return
	var want := channel_anim
	var v: Vector3 = caster.velocity
	if Vector2(v.x, v.z).length() >= walk_threshold and _anim_len(channel_walk_anim) > 0.0:
		want = channel_walk_anim
	if want == &"" or want == _loop_anim:
		return
	_loop_anim = want
	var remain := _channel_end - _now()
	if remain > 0.0:
		caster.play_overlay_animation(String(want), remain)

## Lửa xoay theo con trỏ (chậm, xem turn_speed_deg), thân quay theo lửa theo 8 hướng.
func _steer_stream() -> void:
	var d := data as FlamethrowerSkillData
	if d == null or d.turn_speed_deg <= 0.0 or not is_instance_valid(_stream) or _sc == null:
		return
	var want := _sc.get_mouse_aim_dir(caster.global_position)
	if want != Vector3.ZERO:
		_stream.set_aim(want)
	_face_dir(_stream.aim_dir, d.facing_hysteresis_deg)

## Đổi hướng thân khi dir lệch khỏi hướng hiện tại quá 22,5° + hysteresis.
## (change_direction không bị facing_locked chặn — khóa đó chỉ chặn quay theo phím đi.)
func _face_dir(dir: Vector3, hysteresis_deg: float) -> void:
	var cur_fwd := caster.forward()
	if rad_to_deg(cur_fwd.angle_to(dir)) <= 22.5 + hysteresis_deg:
		return
	caster.change_direction(BaseCharacter.direction_to(Vector3.ZERO, dir))

# ---------- Ngắt / kết thúc ----------

func stop_channel(clear_anim := true) -> void:
	if _winding:
		_cancel_windup(clear_anim)
		return
	if _channeling and is_instance_valid(_stream):
		_clear_anim = clear_anim
		_stop_sound()                           # bị ngắt giữa chừng: tắt tiếng phun
		_stream.stop()                          # phát finished → _on_stream_ended

## Bị ngắt khi chưa ra lửa: mất đòn, trả hồi chiêu (giống nhịp gồng của Tàn Lửa).
func _cancel_windup(clear_anim: bool) -> void:
	_winding = false
	_anim_token += 1
	_clear_anim = clear_anim
	_stop_sound()
	_end_effects()
	if is_instance_valid(_sc):
		_sc.clear_cooldown(data.id)

func _on_any_skill_cast(d: SkillData, _lv: int) -> void:
	if (_channeling or _winding) and d and d.id != data.id:
		stop_channel(false)    # không xóa anim phủ: skill mới vừa đặt anim của nó

func _on_dash_started(_dir: Vector3) -> void:
	stop_channel()

func _on_stream_ended() -> void:
	if not _channeling:
		return
	_channeling = false
	_anim_token += 1                            # hủy lệnh nối loop còn chờ
	_stream = null
	_end_effects()
	# Hồi chiêu đã chạy từ lúc bấm (SkillCaster cộng get_cooldown_delay()); giữ nguyên để
	# đồng hồ không nhảy (vd. 11 s → 5 s khi bị ngắt). Chỉ đặt khi vì lý do nào đó đã hết.
	if is_instance_valid(_sc) and _sc.get_cooldown_left(data) <= 0.0:
		_sc.start_cooldown(data.id, data.get_cooldown(_level))

## Gỡ khóa mặt, gỡ làm chậm, gỡ anim phủ.
func _end_effects() -> void:
	_loop_phase = false
	_loop_anim = &""
	_set_facing_locked(false)
	if is_instance_valid(caster):
		if caster.stats:
			caster.stats.remove_by_source(_slow_source())
		if _clear_anim:
			caster.clear_overlay_animation()

## Tắt tiếng phun (cue trùng id skill, do AudioManager phát lúc skill_cast).
func _stop_sound() -> void:
	AudioManager.stop_sound(data.id if data else skill_id, 0.15)

func _anim_len(anim: StringName) -> float:
	if anim == &"" or not is_instance_valid(caster):
		return 0.0
	return caster.get_animation_length(String(anim))

func _set_facing_locked(on: bool) -> void:
	if is_instance_valid(caster) and &"facing_locked" in caster:
		caster.set(&"facing_locked", on)

func _slow_source() -> StringName:
	return StringName("%s_slow" % skill_id)

static func _now() -> float:
	return Time.get_ticks_msec() / 1000.0

static func _burn_list(status: StatusData, stacks: int) -> Array[StatusData]:
	var out: Array[StatusData] = []
	if status:
		for i in stacks:
			out.append(status)
	return out
