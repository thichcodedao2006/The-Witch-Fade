class_name StagRootStompSkill
extends WoodStagSkillBase

## GĐ2 · Giậm Rễ Gai (đòn thường cận chiến, rootStomp của artifact): khóa chỗ người chơi đứng, vòng báo
## stomp_radius trong tele_time giây, cùng lúc một tia năng lượng bay vòng cung từ miệng tới đó.
## Hết báo: nổ trên đất (groundBurst + SLAM) gây sát thương trong stomp_radius, rồi root_count rễ gai
## trồi quanh điểm giậm (cách root_ring m), mỗi rễ báo root_tele giây rồi đâm trong root_hit_window giây.
## Khoảng cách theo mét của artifact (đổi qua _m()). Sát thương giậm = power của tres.

@export var tele_time := 0.4
@export var stomp_radius := 1.4
## Tia bay: độ vồng (px artifact), cỡ đầu đạn, cỡ ART-HIT lúc tới (artifact: sc .7, nâng 6 px).
@export var bolt_arc_px := 60.0
@export var bolt_scale := 1.0
@export var bolt_hit_scale := 0.7
## Cỡ hiệu ứng nổ so với sheet (ART-BURST* vẽ ở sc .4, ART-SLAM* ở sc ~.3; artifact dùng .5 và .525).
@export var burst_scale := 1.25
@export var slam_scale := 1.75
@export var shake_amount := 3.0
@export var root_count := 4
@export var root_ring := 1.8
@export var root_angle := 0.4
@export var root_tele := 0.1
@export var root_hit_window := 0.2
## Bán kính trúng của rễ (artifact: .42*sc + .3 với sc .6).
@export var root_hit_radius := 0.55
@export var root_power := 4.0
## Cỡ sheet ART-THORN (đã vẽ sẵn đúng cỡ rễ sc .6 của artifact).
@export var root_scale := 1.0
@export var after_wait := 0.25

func _run(_dir: Vector3, _target: Vector3) -> void:
	var to := _ground(_target_pos())
	_face(to)
	_anim("root_summon")
	_circle(to, _m(stomp_radius), tele_time)
	_bolt(_mouth_pos(), to, tele_time)
	if not await _wait(tele_time):
		return
	# Giậm: nổ trên đất (vòng + vết nứt dán phẳng, cột sáng / bụi billboard) + sóng SLAM.
	_fx_ground_once("ART-BURSTG", to, burst_scale)
	_fx_once("ART-BURSTA", to, burst_scale)
	_fx_ground_once("ART-SLAMG", to, slam_scale)
	_fx_once("ART-SLAMA", to, slam_scale)
	_shake(shake_amount)
	AudioManager.play_at(&"stag_hit_impact_close", to)
	_blast(to, _m(stomp_radius), data.get_power(_level), data.get_knockback(_level))
	for j in root_count:
		var a := TAU * j / root_count + root_angle
		_root(to + Vector3(cos(a), 0.0, sin(a)) * _m(root_ring))
	await _wait(after_wait)

## Tia năng lượng (MHV.bolt): đầu đạn sáng + vệt bay theo vòng cung, tới nơi nháy ART-HIT.
func _bolt(from: Vector3, to: Vector3, dur: float) -> void:
	var phase := _phase()
	var orb := StagFx.make("ART-BOLTORB", phase, _px(bolt_scale))
	if orb == null:
		return
	orb.no_depth_test = true
	orb.render_priority = 1
	world().add_child(orb)
	_spawned.append(orb)
	var end := to + Vector3.UP * _px(1.2) * 6.0
	var arc_h := _px(1.2) * bolt_arc_px
	orb.global_position = from
	orb.play(&"play")
	StagSeedTrail.follow(world(), orb, phase, s.vfx_pixel_size)
	var tw := orb.create_tween()
	tw.tween_method(func(u: float) -> void:
		orb.global_position = from.lerp(end, u) + Vector3.UP * sin(PI * u) * arc_h, 0.0, 1.0, dur)
	tw.tween_callback(func() -> void:
		if not is_instance_valid(s):
			orb.queue_free()
			return
		var hit := StagFx.spawn_pooled(world(), "ART-HIT", phase, end, _px(bolt_hit_scale), randf() < 0.5)
		if hit:
			hit.no_depth_test = true
			hit.render_priority = 1
		orb.queue_free())

## Một rễ gai: sheet ART-THORN bắt đầu bằng root_tele giây vết nứt báo, rồi gai trồi lên.
## Chạy độc lập với chiêu (chiêu xong rễ vẫn đâm hết khung trúng).
func _root(pos: Vector3) -> void:
	StagFx.spawn_pooled(world(), "ART-THORN", _phase(), pos, _px(root_scale), randf() < 0.5)
	if not await _wait_free(root_tele):
		return
	var left := root_hit_window
	while left > 0.0:
		if _blast(pos, _m(root_hit_radius), root_power) > 0:
			return
		await get_tree().physics_frame
		if not _alive():
			return
		left -= get_physics_process_delta_time()

## Như _wait nhưng vẫn chạy khi chiêu đã xong (chỉ dừng khi bị hủy / boss chết).
func _wait_free(seconds: float) -> bool:
	var left := seconds
	while left > 0.0:
		await get_tree().physics_frame
		if not _alive():
			return false
		left -= get_physics_process_delta_time()
	return _alive()

func _alive() -> bool:
	return not _cancelled and is_instance_valid(s) and not (s.health and s.health.is_dead)
