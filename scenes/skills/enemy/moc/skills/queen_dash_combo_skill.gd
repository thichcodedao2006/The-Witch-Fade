class_name QueenDashComboSkill
extends QueenSkillBase

## Chiêu 1 GĐ2 · Lao kích liên hoàn:
## 3 cú lao 22 m/s (cú 3 ×1,3 tốc + to hơn), mỗi cú: vạch đỏ báo → lao qua người chơi.
## Vệt độc mỗi 1 m trên đường lao, nổ sau 0,4 s. Cú cuối nổ tầng Mạnh r 3 m rồi boss kiệt sức 2 s.

@export var dash_count := 3
@export var dash_speed := 22.0
## Cú lao cuối: nhân tốc độ / sát thương / bề rộng vạch báo.
@export var final_speed_mult := 1.3
@export var final_power_mult := 1.3
@export var final_width_mult := 1.3
@export var first_windup := 0.6
@export var windup := 0.4
@export var dash_width := 2.0
@export var overshoot := 3.0
@export var wake_radius := 1.08
@export var wake_delay := 0.4
## Sát thương vệt độc = power × tỉ lệ này.
@export var wake_power_ratio := 0.3
@export var wake_status: StatusData
@export var impact_radius := 3.0
@export var exhaust_time := 2.0
@export var burst_frames: SpriteFrames

func _run(_dir: Vector3, _target: Vector3) -> void:
	var power := data.get_power(_level)
	for i in dash_count:
		var last := i == dash_count - 1
		_face(_target_pos())
		_anim("enrage" if last else "move")
		var dir := _dir_to(_target_pos())
		var length := q.flat_distance(_target_pos()) + overshoot
		var w := first_windup if i == 0 else windup
		_line(q.global_position, dir, length, dash_width * (final_width_mult if last else 1.0), COL_RED, w)
		if last:
			_charge_rumble(2.0, w)
		if not await _wait(w):
			return
		var speed := dash_speed * (final_speed_mult if last else 1.0)
		AudioManager.play_follow(&"queen_dash_whoosh", q)
		if not await _dash(dir, length, speed, power * (final_power_mult if last else 1.0), 3 if last else 2, _wake):
			return

	var center := _on_ground(q.global_position)
	_vfx_once(&"burst", q.global_position + Vector3.UP * 1.2, burst_frames, 1.2)
	_strong_fx(center, impact_radius, &"red", Color(1.0, 0.35, 0.16))
	AudioManager.play_at(&"queen_dash_slam", center)
	_blast(center, impact_radius, power, data.get_knockback(_level))
	_juice(3)

	# Kiệt sức: cửa sổ phản công
	_anim(q.anim_idle)
	_circle(q.global_position, 1.8, COL_GREEN, exhaust_time, false, true)
	_exhausted(exhaust_time)
	_sag(18.0, exhaust_time)
	await _wait(exhaust_time)

func _wake(pos: Vector3) -> void:
	var p := _on_ground(pos)
	var wake := _ground_fx(&"fx_poison_wake", p, wake_radius)
	if wake:
		wake.speed_scale = Vfx.anim_length(QueenFx.FRAMES, &"fx_poison_wake") / wake_delay
	var statuses: Array[StatusData] = []
	if wake_status:
		statuses.append(wake_status)
	var power := data.get_power(_level) * wake_power_ratio
	# Sủi bọt 0,4 s rồi nổ: vòng tím r 26 px, 5 tia, 2 khói tím, quầng r 30 px; trúng: tầng Nhẹ + Độc.
	get_tree().create_timer(wake_delay, false).timeout.connect(func() -> void:
		if _ok():
			var col := Color(0.7, 0.35, 1.0)
			_shock(p, 26.0 * QueenFx.PX, &"poison")
			QueenFx.burst(world(), &"p_spark_streak", p + Vector3.UP * 0.2, 5, 4.0, 0.25, 0.0, 1.0, col, 80.0)
			QueenFx.burst(world(), &"p_smoke_puff", p + Vector3.UP * 0.3, 2, 1.0, 0.9, 0.5, 1.6,
				Color(0.67, 0.35, 1.0, 0.45), 60.0, Vector3.UP, true, 2.0)
			QueenFx.glow(world(), &"p_glow_ground", p, 0.3, 30.0 * QueenFx.PX, Color(col, 0.6))
			if _blast(p, wake_radius, power, 0.0, statuses) > 0:
				_juice(1))
