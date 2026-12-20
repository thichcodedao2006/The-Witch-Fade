class_name StagLeafSwipeSkill
extends WoodStagSkillBase

## GĐ1 · Quét Gạc Lá (đòn thường cận chiến): quét gạc, khung trúng 0,2 s → vệt quét (SLASH) trước mặt,
## đánh trúng vùng trước mặt boss + đẩy lùi; cùng lúc 3 lá ngắn bay từ đỉnh đầu theo hướng quét.
## Khoảng cách / tốc độ theo mét của artifact (đổi qua _m()).

@export var hit_time := 0.2
## Tâm vùng đánh cách boss (m) và bán kính vùng đánh (m).
@export var slash_dist := 1.2
@export var slash_radius := 1.6
## Vệt quét: độ cao thêm (m). Sheet ART-SLASH (vẽ lại từ mh_vfx.js của artifact) đã nâng sẵn
## 110 px artifact như oy của artifact, nên để 0. Hệ số pixel_size 1 = cỡ như artifact so với thân boss.
@export var slash_height := 0.0
@export var slash_scale := 1.0
@export var slash_code := "ART-SLASH"
@export var leaf_count := 3
@export var leaf_spread := 0.4
@export var leaf_speed := 7.0
@export var leaf_life := 0.5
@export var leaf_power := 3.5
@export var leaf_scale := 1.6
@export var after_wait := 0.3

func _run(_dir: Vector3, _target: Vector3) -> void:
	_face(_target_pos())
	_anim("antler_swipe")
	if not await _wait(hit_time):
		return
	var d := _dir_to(_target_pos())
	var front := s.global_position + d * _m(slash_dist)
	var slash := _fx(slash_code, front + Vector3.UP * slash_height, slash_scale, _is_left(d))
	if slash:
		slash.no_depth_test = true   # artifact vẽ vệt quét ở lớp trước, không bị thân boss che
	AudioManager.play_at(&"stag_hit_impact_close", front)
	if _blast(front, _m(slash_radius), data.get_power(_level), data.get_knockback(_level)) > 0:
		_shake(4.0)
	AudioManager.play_at(&"stag_leaf_whoosh", _crown_pos())
	for i in leaf_count:
		var a := (i - (leaf_count - 1) * 0.5) * leaf_spread
		_shoot("LEAF", &"crown", _rot(d, a), leaf_speed, leaf_speed * leaf_life, leaf_power, leaf_scale)
	await _wait(after_wait)
