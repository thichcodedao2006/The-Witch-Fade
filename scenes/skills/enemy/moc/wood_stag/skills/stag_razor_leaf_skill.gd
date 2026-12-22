class_name StagRazorLeafSkill
extends WoodStagSkillBase

## GĐ1 · Lá Phi Đao (đòn thường tầm trung): quét gạc, lốc lá quanh thân 0,7 s; ở 0,25 s
## 5 lá xoay bay hình quạt từ đỉnh đầu.

@export var release_time := 0.25
@export var storm_life := 0.7
## Lốc lá ART-LEAFSTORM (vẽ lại từ mh_vfx.js của artifact), hệ số 1 = cỡ như artifact so với thân boss.
@export var storm_code := "ART-LEAFSTORM"
@export var storm_scale := 1.0
@export var leaf_count := 5
@export var leaf_spread := 0.22
@export var leaf_speed := 8.0
@export var leaf_life := 1.3
@export var leaf_scale := 1.6
@export var after_wait := 0.3

func _run(_dir: Vector3, _target: Vector3) -> void:
	_face(_target_pos())
	_anim("antler_swipe")
	var storm := _fx(storm_code, s.global_position, storm_scale, false, storm_life, true)
	if storm:
		storm.no_depth_test = true   # artifact vẽ lốc ở lớp trước: bao quanh thân, không bị thân che
	_sfx_follow(&"stag_wind_blowing", true, storm_life, 0.2)
	if not await _wait(release_time):
		return
	var d := _dir_to(_target_pos())
	AudioManager.play_at(&"stag_leaf_whoosh", _crown_pos())
	for i in leaf_count:
		var a := (i - (leaf_count - 1) * 0.5) * leaf_spread
		_shoot("LEAF", &"crown", _rot(d, a), leaf_speed, leaf_speed * leaf_life,
			data.get_power(_level), leaf_scale)
	_shake(1.5)
	await _wait(after_wait)
