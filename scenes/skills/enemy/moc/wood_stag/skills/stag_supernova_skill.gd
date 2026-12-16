class_name StagSupernovaSkill
extends WoodStagSkillBase

## GĐ3 · Siêu Tân Tinh (supernova của artifact): boss gồng (enrage), ngọc ngực sáng lớn; một hố đen (ART-HOLE)
## bám đỉnh đầu phình từ hole_sc_from → hole_sc_to trong nova_charge giây. Dưới chân là vùng hút bán kính
## nova_radius (ART-NOVAFIELD dán đất: nền tối đậm dần, viền nhấp nháy, hạt sáng chảy vào tâm) kéo người
## chơi về phía boss pull_speed m/s (không kéo khi đang lướt, dừng cách tâm stop_dist m).
## Hết giờ: nổ (BURST/SLAM sc 1,4, NOVA sc 1,5: vòng sóng dán đất ART-NOVAG + ngôi sao đen ART-NOVASTAR
## + nổ năng lượng ART-BURSTE chậm 0,6), ai còn trong nova_radius nhận power của tres + Độc + đẩy lùi.
## Khoảng cách theo mét của artifact (đổi qua _m()).

@export var nova_charge := 2.8
@export var nova_radius := 4.5
@export var pull_speed := 1.7
@export var stop_dist := 1.3
@export var glow_scale := 2.5
## ART-HOLE vẽ ở sc 1,1 (artifact: sc .3 → .8 bám đỉnh đầu).
@export var hole_sc_from := 0.3
@export var hole_sc_to := 0.8
## Nền vùng hút: độ đục lúc đầu / lúc nổ (artifact: .25 → .5, viền nhấp nháy riêng).
@export var field_alpha_from := 0.5
@export var field_alpha_to := 1.0
## Nổ: boom STAG-03 sc 1,4 (ART-BURST* vẽ ở .4, ART-SLAM* ~.3) và NOVA sc 1,5.
@export var burst_scale := 3.5
@export var slam_scale := 4.9
@export var nova_sc := 1.5
@export var statuses: Array[StatusData] = []
@export var after_wait := 0.9

const FIELD_PX := 200.0      # bán kính vùng trong sheet ART-NOVAFIELD / ART-NOVAFLASH (px texture)

func _run(_dir: Vector3, _target: Vector3) -> void:
	_anim("enrage")
	var center := _ground(s.global_position)
	var R := _m(nova_radius)
	var glow := _fx_follow_point("ART-CHESTGLOW", &"crown", glow_scale, nova_charge)
	if glow:
		glow.no_depth_test = true
	var hole := _fx_follow_point("ART-HOLE", &"crown", hole_sc_from / 1.1, nova_charge)
	if hole:
		hole.no_depth_test = true
		hole.render_priority = 1
	var field := StagFx.spawn_ground(world(), "ART-NOVAFIELD", 2, center, R / FIELD_PX)
	if field:
		field.modulate.a = field_alpha_from
		_spawned.append(field)
	var t := 0.0
	while t < nova_charge:
		await get_tree().physics_frame
		if not _ok():
			return
		var dt := get_physics_process_delta_time()
		t += dt
		var k := minf(t / nova_charge, 1.0)
		if is_instance_valid(hole):
			hole.pixel_size = _px(lerpf(hole_sc_from, hole_sc_to, k) / 1.1)
		if is_instance_valid(field):
			field.modulate.a = lerpf(field_alpha_from, field_alpha_to, k)
		_pull(center, dt)
	if is_instance_valid(field):
		field.queue_free()
	_boom(center, R)
	await _wait(after_wait)

## Kéo người chơi về tâm (artifact: tối đa pull_speed·dt mỗi khung, dừng cách tâm stop_dist).
func _pull(center: Vector3, dt: float) -> void:
	var p := _target_node() as CharacterBody3D
	if p == null or not _can_pull(p):
		return
	var to := center - p.global_position
	to.y = 0.0
	var d := to.length()
	var step := minf(d - _m(stop_dist), _m(pull_speed) * dt)
	if d > 0.001 and step > 0.0:
		p.move_and_collide(to / d * step)

func _boom(center: Vector3, R: float) -> void:
	_shake(10.0)
	ScreenFX.flash(0.6, 0.5, Color(0.95, 0.9, 1.0))
	var ph := _phase()
	StagFx.spawn_ground_pooled(world(), "ART-BURSTG", ph, center, _px(burst_scale))
	StagFx.spawn_pooled(world(), "ART-BURSTA", ph, center, _px(burst_scale))
	StagFx.spawn_ground_pooled(world(), "ART-SLAMG", ph, center, _px(slam_scale))
	StagFx.spawn_pooled(world(), "ART-SLAMA", ph, center, _px(slam_scale))
	# NOVA: vòng sóng dán đất (sheet nửa độ phân giải → px × 2), sao đen, nổ năng lượng cao 60·S px.
	StagFx.spawn_ground_pooled(world(), "ART-NOVAG", 2, center, _px(nova_sc * 2.0))
	var star := StagFx.spawn(world(), "ART-NOVASTAR", 2, center, _px(nova_sc))
	if star:
		star.no_depth_test = true
	var S := nova_sc * 1.35
	var be := StagFx.spawn(world(), "ART-BURSTE", 2, center + Vector3.UP * 60.0 * S * 1.2 * s.vfx_pixel_size,
		_px(S * 2.4 / (0.9 * 1.35)))
	if be:
		be.no_depth_test = true
		be.speed_scale = 0.6
	# đĩa sáng dán đất bung 1,3 lần rồi tắt trong 0,6 s
	var fl := StagFx.make("ART-NOVAFLASH", 2, R / FIELD_PX)   # 1 khung: tự đặt phẳng, không để tự hủy theo anim
	if fl:
		fl.billboard = BaseMaterial3D.BILLBOARD_DISABLED
		world().add_child(fl)
		fl.global_basis = Basis(Vector3.RIGHT, -PI * 0.5)
		fl.global_position = center + Vector3.UP * 0.04
		var tw := fl.create_tween().set_parallel()
		tw.tween_property(fl, "scale", Vector3.ONE * 1.3, 0.6)
		tw.tween_property(fl, "modulate:a", 0.0, 0.6)
		tw.chain().tween_callback(fl.queue_free)
	_blast(center, R, data.get_power(_level), data.get_knockback(_level), statuses)

## Không kéo khi người chơi đang lướt hoặc đang bị đẩy lùi.
func _can_pull(p: Node3D) -> bool:
	if p.has_method("_is_dashing") and p.call("_is_dashing"):
		return false
	var f = p.get("fsm")
	if f and f.current_state and f.current_state == f.states.get("hurt"):
		return false
	return true
