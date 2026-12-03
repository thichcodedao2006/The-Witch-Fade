class_name FlamethrowerSkill
extends SkillInstance

## HOA-01 Phóng Hỏa: giữ phím → nón ngắm; thả phím → phun lửa duration giây.
## Vừa đi vừa phun (chậm theo move_speed_mult). Hướng phun và hướng mặt khóa tới khi xong.
## Dùng skill khác, đánh thường, lướt, chết hoặc bị khóa điều khiển → lửa tắt.
## Hồi chiêu bắt đầu khi lửa tắt.

@export var stream_scene: PackedScene
## Animation phủ khi phun (nên là anim lặp). Để trống: giữ walk/idle bình thường.
@export var channel_anim: StringName = &""

var _stream: Flamethrower
var _channeling := false
var _clear_anim := true
var _level := 1
var _sc: SkillCaster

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
	# Không cho dùng lại trong lúc phun; khi lửa tắt sẽ đặt lại hồi chiêu thật.
	var d := data as FlamethrowerSkillData
	return d.duration if d else 0.0

func is_channeling() -> bool:
	return _channeling

# ---------- Thi triển ----------

func _execute(level: int, dir: Vector3, _target: Vector3) -> void:
	var d := data as FlamethrowerSkillData
	if d == null:
		push_warning("%s: cần FlamethrowerSkillData" % skill_id)
		return
	stop_channel()
	_level = level
	# SkillCaster đã quay mặt theo dir trước khi gọi execute().
	_stream = spawn_entity(stream_scene, caster.global_position, level, dir,
		_configure_stream.bind(d, level)) as Flamethrower
	if _stream == null:
		return
	_channeling = true
	_clear_anim = true
	_stream.finished.connect(_on_stream_ended)
	_stream.tree_exiting.connect(_on_stream_ended)
	_set_facing_locked(true)
	if caster.stats and d.move_speed_mult < 1.0:
		caster.stats.add_modifier(Constants.Stat.MOVE_SPEED, Constants.ModifierOp.MULTIPLY,
			d.move_speed_mult, _slow_source(), d.duration + 0.5)
	if channel_anim != &"":
		caster.play_overlay_animation(String(channel_anim), d.duration)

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

func _physics_process(_delta: float) -> void:
	if _channeling and _sc and not _sc.input_enabled:    # hội thoại / cutscene
		stop_channel()

# ---------- Ngắt / kết thúc ----------

func stop_channel(clear_anim := true) -> void:
	if _channeling and is_instance_valid(_stream):
		_clear_anim = clear_anim
		_stream.stop()                          # phát finished → _on_stream_ended

func _on_any_skill_cast(d: SkillData, _lv: int) -> void:
	if _channeling and d and d.id != data.id:
		stop_channel(false)    # không xóa anim phủ: skill mới vừa đặt anim của nó

func _on_dash_started(_dir: Vector3) -> void:
	stop_channel()

func _on_stream_ended() -> void:
	if not _channeling:
		return
	_channeling = false
	_stream = null
	_set_facing_locked(false)
	if is_instance_valid(caster):
		if caster.stats:
			caster.stats.remove_by_source(_slow_source())
		if _clear_anim and channel_anim != &"":
			caster.clear_overlay_animation()
	if is_instance_valid(_sc):
		_sc.start_cooldown(data.id, data.get_cooldown(_level))

func _set_facing_locked(on: bool) -> void:
	if is_instance_valid(caster) and &"facing_locked" in caster:
		caster.set(&"facing_locked", on)

func _slow_source() -> StringName:
	return StringName("%s_slow" % skill_id)

static func _burn_list(status: StatusData, stacks: int) -> Array[StatusData]:
	var out: Array[StatusData] = []
	if status:
		for i in stacks:
			out.append(status)
	return out
