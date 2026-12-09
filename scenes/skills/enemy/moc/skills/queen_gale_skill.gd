class_name QueenGaleSkill
extends QueenSkillBase

## Chiêu 3 GĐ1 · Cuồng phong ong chúa (dồn ép duy nhất của GĐ1):
## 1. Vòng gió 11 m quanh tâm đấu trường (home_position), boss bay vòng bán kính 10 m, 1 vòng / 2,5 s
##    trong 5 s: gai độc mỗi 0,25 s (đón đầu 0,45 s) + quạt 3 gai to 30° mỗi 1 s.
## 2. Ngòi chúa: anim enrage, màn tối, vạch lao rộng 2 m dài (khoảng cách + 4 m) 0,8 s
##    → lao 28 m/s, trúng = tầng Mạnh + đẩy lùi → nổ tầng Mạnh bán kính 3,5 m ở cuối đường.
## 3. Cửa sổ phản công 2 s: boss đứng thở, vòng xanh rút dần dưới chân.

const FAN_WARN := 0.2

@export var spike_scene: PackedScene
## Sát thương gai = power × tỉ lệ này (power của skill là cú Ngòi chúa).
@export var spike_power_ratio := 0.25
@export var burst_frames: SpriteFrames

@export_group("Bay vòng")
@export var orbit_radius := 10.0
@export var gale_radius := 11.0
@export var orbit_period := 2.5
@export var orbit_time := 5.0
@export var max_speed := 34.0
@export var spike_interval := 0.25
@export var spike_speed := 15.0
@export var spike_range := 22.0
@export var spike_lead := 0.45
@export var fan_interval := 1.0
@export var fan_count := 3
@export var fan_deg := 30.0
@export var big_spike_size := 1.4

@export_group("Ngòi chúa")
@export var sting_windup := 0.8
@export var sting_width := 2.0
@export var sting_overshoot := 4.0
@export var sting_speed := 28.0
@export var impact_radius := 3.5
## Sát thương nổ cuối đường = power × tỉ lệ này.
@export var impact_power_ratio := 0.8
@export var punish_time := 2.0

func _run(_dir: Vector3, _target: Vector3) -> void:
	if not await _orbit():
		return
	if not await _royal_sting():
		return
	# Cửa sổ phản công
	_anim(q.anim_idle)
	_circle(q.global_position, 1.8, COL_GREEN, punish_time, false, true)
	_exhausted(punish_time)
	await _wait(punish_time)

func _orbit() -> bool:
	var center := q.home_position
	_circle(center, gale_radius, COL_WHITE, orbit_time + 0.6, false)
	_anim("move")
	var off := q.global_position - center
	var a := atan2(off.z, off.x)
	var t := 0.0
	var spike_t := 0.0
	var fan_t := 0.0
	var spike_power := data.get_power(_level) * spike_power_ratio
	var fan_dirs: Array[Vector3] = []
	while t < orbit_time:
		var dt := get_physics_process_delta_time()
		a += TAU / orbit_period * dt
		var want := center + Vector3(cos(a), 0.0, sin(a)) * orbit_radius
		var to := want - q.global_position
		to.y = 0.0
		var v := to / maxf(dt, 0.001)
		if v.length() > max_speed:
			v = v.normalized() * max_speed
		q.set_forced_move(Vector2(v.x, v.z))
		_face(_target_pos())

		spike_t += dt
		fan_t += dt
		if spike_t >= spike_interval:
			spike_t = 0.0
			_fire(spike_scene, _dir_to(_lead(spike_lead), _sting_pos()), spike_speed, spike_power, spike_range)
		# Vạch báo quạt 0,2 s trước khi bắn (fx_fan_warn_poison).
		if fan_dirs.is_empty() and fan_t >= fan_interval - FAN_WARN:
			fan_dirs = _fan(_dir_to(_target_pos(), _sting_pos()), fan_count, fan_deg)
			_fan_warn(fan_dirs, COL_POISON, FAN_WARN)
		if fan_t >= fan_interval:
			fan_t = 0.0
			_shake(3.0)
			for d in fan_dirs:
				_fire(spike_scene, d, spike_speed, spike_power, spike_range, big_spike_size)
			fan_dirs.clear()

		await get_tree().physics_frame
		if not _ok():
			return false
		t += dt
	q.clear_forced_move()
	return true

func _royal_sting() -> bool:
	_face(_target_pos())
	_anim("enrage")
	ScreenFX.dim_world(0.35, 0.2)
	var dir := _dir_to(_target_pos())
	var length := q.flat_distance(_target_pos()) + sting_overshoot
	_line(q.global_position, dir, length, sting_width, COL_RED, sting_windup)
	var glow := _charge(_sting_pos().y - q.global_position.y, &"red", sting_windup, 1.5)
	_charge_rumble(2.0, sting_windup)
	var ok := await _wait(sting_windup)
	ScreenFX.undim(0.2)
	if glow:
		glow.queue_free()
	if not ok:
		return false

	# Lao
	if not await _dash(dir, length, sting_speed, data.get_power(_level), 3,
			func(p: Vector3) -> void:
				_ground_fx(&"fx_scorch", p, 0.67, 1.4, 0.5)
				# Lõi sáng cam của vết cháy.
				QueenFx.glow(world(), &"p_glow_ground", _on_ground(p), 1.4, 0.4, Color(1.0, 0.55, 0.15, 0.7))
				QueenFx.burst(world(), &"p_ember", _on_ground(p) + Vector3.UP * 0.3, 3, 2.0, 0.6, 1.0, 1.5)):
		return false

	# Nổ tầng Mạnh ở cuối đường
	var center := _on_ground(q.global_position)
	_vfx_once(&"burst", q.global_position + Vector3.UP * 1.2, burst_frames, 1.3)
	_strong_fx(center, impact_radius, &"orange", Color(1.0, 0.48, 0.24))
	_blast(center, impact_radius, data.get_power(_level) * impact_power_ratio, data.get_knockback(_level))
	_juice(3)
	return true

