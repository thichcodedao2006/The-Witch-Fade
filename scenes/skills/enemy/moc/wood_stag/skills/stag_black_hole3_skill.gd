class_name StagBlackHole3Skill
extends StagBlackHoleSkill

## GĐ3 · Hố Đen Hắc Tinh (blackHole3 của artifact): gồng (anim enrage) với ngọc ngực sáng intro_time giây,
## rồi bắn liền hole_count khối đen vào chỗ người chơi, mỗi khối cách nhau hole_gap giây (anim shockwave).
## Mỗi khối nở thành hố đen như Hố Đen Mầm nhưng sống ngắn hơn, hút mạnh hơn, nổ to hơn và gây Độc
## (boom_statuses). Hố chồng lên nhau ép người chơi vào góc. Logic hố / khối bay kế thừa StagBlackHoleSkill.

@export var intro_time := 0.6
@export var hole_count := 3
@export var hole_gap := 0.85

func _init() -> void:
	flight_time = 0.35
	hole_life = 1.9
	hole_radius = 4.2
	pull = 2.8
	core_power = 1.8
	boom_radius = 2.3
	# artifact: nổ sc = boom / 2,2 × (.7 | .9)
	burst_scale = 1.75 * 2.3 / 2.2
	slam_scale = 2.45 * 2.3 / 2.2
	burste_scale = 1.0 * 2.3 / 2.2
	after_wait = 0.6

func _run(_dir: Vector3, _target: Vector3) -> void:
	_anim("enrage")
	var glow := _fx_follow_point("ART-CHESTGLOW", &"crown", 1.0, intro_time)
	if glow:
		glow.no_depth_test = true
	if not await _wait(intro_time):
		return
	for i in hole_count:
		_face(_target_pos())
		_anim("shockwave")
		_orb_fly(_crown_pos(), _ground(_target_pos()))
		_shake(2.0)
		if not await _wait(hole_gap):
			return
	await _wait(after_wait)
