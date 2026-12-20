class_name StagBlackHoleSkill
extends WoodStagSkillBase

## GĐ2 · Hố Đen Mầm (blackHole của artifact): tụ năng lượng trước ngực (anim shockwave) glow_time
## giây, ném (anim throw) một khối đen bay vòng cung flight_time giây vào chỗ người chơi. Chạm đất nở
## thành hố đen hole_life giây: hút người chơi trong hole_radius (mạnh hơn khi gần tâm, trừ lúc lướt),
## đứng sát lõi (core_radius) nhận core_power mỗi core_tick giây. Hết giờ hố nổ bán kính boom_radius:
## power của tres + đẩy lùi. Khoảng cách / tốc độ theo mét của artifact (đổi qua _m()).

@export var glow_time := 0.5
@export var throw_time := 0.2
@export var flight_time := 0.45
@export var orb_arc_px := 60.0
@export var orb_scale := 1.0
@export var hole_life := 2.6
@export var hole_radius := 4.0
@export var pull := 2.3
@export var core_radius := 0.8
@export var core_power := 1.5
@export var core_tick := 0.3
@export var boom_radius := 2.2
## Hố nổi cao hole_px (px artifact) trên mặt đất (artifact: 40).
@export var hole_px := 40.0
@export var hole_scale := 1.0
## Cỡ nổ so với sheet: ART-BURST* vẽ ở sc .4, ART-SLAM* ~.3, ART-BURSTE ở .9 (artifact: .7, .735, .9).
@export var burst_scale := 1.75
@export var slam_scale := 2.45
@export var burste_scale := 1.0
@export var after_wait := 0.8
## Hiệu ứng kèm khi trúng vụ nổ (GĐ3 Hắc Tinh: Độc).
@export var boom_statuses: Array[StatusData] = []

func _run(_dir: Vector3, _target: Vector3) -> void:
	_face(_target_pos())
	_anim("shockwave")
	var glow := _fx_follow_point("ART-CHESTGLOW", &"crown", 1.0, glow_time + throw_time)
	if glow:
		glow.no_depth_test = true
	if not await _wait(glow_time):
		return
	_anim("throw")
	if not await _wait(throw_time):
		return
	var to := _ground(_target_pos())
	_orb_fly(_crown_pos(), to)
	_shake(2.0)
	await _wait(after_wait)

## Khối đen bay vòng cung; tới nơi gọi _hole. Chạy độc lập với chiêu.
func _orb_fly(from: Vector3, to: Vector3) -> void:
	var phase := _phase()
	var orb := StagFx.make("ART-ORB", phase, _px(orb_scale))
	if orb == null:
		_hole(to)
		return
	orb.no_depth_test = true
	orb.render_priority = 1
	world().add_child(orb)
	orb.global_position = from
	orb.play(&"play")
	var end := to + Vector3.UP * hole_px * 1.2 * s.vfx_pixel_size
	var arc_h := orb_arc_px * 1.2 * s.vfx_pixel_size
	var t := 0.0
	while t < flight_time:
		await get_tree().physics_frame
		if not is_instance_valid(orb):
			return
		if not _alive():
			orb.queue_free()
			return
		t += get_physics_process_delta_time()
		var u := minf(t / flight_time, 1.0)
		orb.global_position = from.lerp(end, u) + Vector3.UP * sin(PI * u) * arc_h
	orb.queue_free()
	_hole(to)

func _hole(pos: Vector3) -> void:
	var phase := _phase()
	var R := _m(hole_radius)
	var mk_r := StagMarker.new()
	world().add_child(mk_r)
	mk_r.ring(_ground(pos), R, TELE_RING_COLORS[clampi(phase, 0, 2)], hole_life)
	var mk_b := StagMarker.new()
	world().add_child(mk_b)
	mk_b.ring(_ground(pos), _m(boom_radius), StagMarker.phase_color(phase).lightened(0.6), hole_life)
	var spr := StagFx.make("ART-HOLE", phase, _px(hole_scale))
	if spr:
		spr.no_depth_test = true
		spr.render_priority = 1
		world().add_child(spr)
		spr.global_position = pos + Vector3.UP * hole_px * 1.2 * s.vfx_pixel_size
		spr.play(&"play")
	var t := 0.0
	var tk := 0.0
	while t < hole_life:
		await get_tree().physics_frame
		if not _alive():
			if is_instance_valid(spr):
				spr.queue_free()
			return
		var dt := get_physics_process_delta_time()
		t += dt
		if is_instance_valid(spr):
			# artifact: lớn dần từ 0 trong 0,35 s, rồi sc .6 → 1,1 theo thời gian sống (sheet vẽ ở 1,1).
			var k := minf(1.0, t / 0.35)
			spr.pixel_size = _px(hole_scale * (0.6 + 0.5 * minf(1.0, t / hole_life)) / 1.1 * k)
		var player := _target_node()
		if player == null:
			continue
		var to := pos - player.global_position
		to.y = 0.0
		var d := maxf(to.length(), 0.001)
		if d < R and _can_pull(player):
			var step := minf(_m(pull) * (1.0 - d / R * 0.5) * dt, d)
			(player as CharacterBody3D).move_and_collide(to / d * step)
		tk -= dt
		if d < _m(core_radius) and tk <= 0.0:
			if _blast(pos, _m(core_radius), core_power) > 0:
				tk = core_tick
	if is_instance_valid(spr):
		spr.queue_free()
	# Nổ: groundBurst + SLAM (boom STAG-03) và nổ năng lượng BURST.
	AudioManager.play_at(&"stag_black_hole_impact", pos)
	ScreenFX.shake(6.0)
	StagFx.spawn_ground_pooled(world(), "ART-BURSTG", phase, _ground(pos), _px(burst_scale))
	StagFx.spawn_pooled(world(), "ART-BURSTA", phase, pos, _px(burst_scale))
	StagFx.spawn_ground_pooled(world(), "ART-SLAMG", phase, _ground(pos), _px(slam_scale))
	StagFx.spawn_pooled(world(), "ART-SLAMA", phase, pos, _px(slam_scale))
	var be := StagFx.spawn(world(), "ART-BURSTE", phase, pos, _px(burste_scale))
	if be:
		be.no_depth_test = true
	_blast(pos, _m(boom_radius), data.get_power(_level), data.get_knockback(_level), boom_statuses)

## Không hút khi người chơi đang lướt hoặc đang bị đẩy lùi (trạng thái hurt).
func _can_pull(p: Node3D) -> bool:
	if not (p is CharacterBody3D):
		return false
	if p.has_method("_is_dashing") and p.call("_is_dashing"):
		return false
	var f = p.get("fsm")
	if f and f.current_state and f.current_state == f.states.get("hurt"):
		return false
	return true

func _alive() -> bool:
	return not _cancelled and is_instance_valid(s) and not (s.health and s.health.is_dead)
