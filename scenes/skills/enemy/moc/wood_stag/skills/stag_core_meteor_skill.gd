class_name StagCoreMeteorSkill
extends WoodStagSkillBase

## GĐ3 · Sao Băng Lõi (coreMeteor của artifact): gồng (enrage), ngọc ngực sáng lớn glow_time giây, rồi
## (anim shockwave) phóng orb_count khối năng lượng (ART-ORB) bung ra PHÍA SAU boss (quạt lệch orb_spread
## rad mỗi khối, cách nhau orb_interval giây). Sau home_delay giây khối tự dẫn: tốc độ tăng dần
## start_speed + t × speed_gain (tối đa max_speed), xoay về phía người chơi tối đa turn_rate rad/giây
## tới home_time giây thì bay thẳng; sống orb_life giây. Trúng gây Độc (statuses), xuyên qua.
## Tốc độ theo mét của artifact (đổi qua _m()). Sát thương mỗi khối = power của tres.

@export var glow_time := 0.6
## ART-CHESTGLOW vẽ theo chestGlow thường; bản "lớn" của artifact to ~3 lần.
@export var glow_scale := 2.5
@export var orb_count := 7
@export var orb_spread := 0.42
@export var orb_interval := 0.07
@export var launch_speed := 6.0
@export var home_delay := 0.2
@export var start_speed := 5.0
@export var speed_gain := 2.0
@export var max_speed := 8.0
@export var turn_rate := 4.2
@export var home_time := 1.7
@export var orb_life := 3.0
## ART-ORB vẽ ở cỡ khối Hố Đen; đạn orb của artifact nhỏ hơn (~.7).
@export var orb_scale := 0.7
@export var statuses: Array[StatusData] = []
@export var after_wait := 0.8

func _run(_dir: Vector3, _target: Vector3) -> void:
	_face(_target_pos())
	_anim("enrage")
	var glow := _fx_follow_point("ART-CHESTGLOW", &"crown", glow_scale, glow_time)
	if glow:
		glow.no_depth_test = true
	if not await _wait(glow_time):
		return
	_anim("shockwave")
	var back := -_dir_to(_target_pos())
	for i in orb_count:
		var d := _rot(back, (i - (orb_count - 1) * 0.5) * orb_spread)
		var p := _shoot("ART-ORB", &"crown", d, launch_speed, 999.0, data.get_power(_level), orb_scale, true, statuses)
		if p:
			_home(p)
		if not await _wait(orb_interval):
			return
	await _wait(after_wait)

## Dẫn một khối về phía người chơi. Chạy độc lập với chiêu; boss chết / chiêu bị hủy thì xóa khối.
func _home(p: StagProjectile) -> void:
	var gen := p.pool_gen
	var t := 0.0
	while t < orb_life:
		await get_tree().physics_frame
		if not StagProjectile.is_live(p, gen):           # đã về kho / bị chiêu khác lấy lại
			return
		if _cancelled or not is_instance_valid(s) or (s.health and s.health.is_dead):
			p.despawn()
			return
		var dt := get_physics_process_delta_time()
		t += dt
		if t < home_delay:
			continue
		var v := p._velocity
		v.y = 0.0
		var cur := v.normalized() if v.length() > 0.001 else Vector3.FORWARD
		var sp := _m(minf(max_speed, start_speed + t * speed_gain))
		if t < home_time:
			var want := _target_pos() - p.global_position
			want.y = 0.0
			if want.length() > 0.001:
				var turn := clampf(cur.signed_angle_to(want.normalized(), Vector3.UP), -turn_rate * dt, turn_rate * dt)
				cur = cur.rotated(Vector3.UP, turn)
		p._velocity = cur * sp
	if StagProjectile.is_live(p, gen):
		p.despawn()
