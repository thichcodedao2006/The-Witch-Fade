class_name StagGoreStompSkill
extends StagRootStompSkill

## GĐ3 · Húc + giậm Hắc Tinh (đòn thường cận chiến, goreStomp của artifact): gộp 2 đòn gần của GĐ1 + GĐ2.
## 1) Húc (horn): quét gạc, sau horn_hit_time giây vệt quét SLASH trước mặt, trúng vùng trước mặt + đẩy lùi.
## 2) Giậm: như Giậm Rễ Gai nhưng không mọc rễ: khóa chỗ người chơi, vòng báo + tia bay từ miệng
##    trong tele_time, nổ dưới đất trong stomp_radius.
## Sát thương giậm = power của tres; húc dùng horn_power / horn_knockback (artifact: horn 80, giậm 90).
## Các biến tele_time, stomp_radius, burst_scale… kế thừa từ StagRootStompSkill.

@export var horn_hit_time := 0.2
## Tâm vùng húc cách boss (m) và bán kính vùng húc (m), như Quét Gạc Lá.
@export var horn_dist := 1.2
@export var horn_radius := 1.6
@export var horn_power := 8.0
@export var horn_knockback := 4.0
@export var horn_slash_scale := 1.0
## Nghỉ sau cú húc trước khi giậm (artifact: .3).
@export var horn_recover := 0.3

func _init() -> void:
	tele_time = 0.45
	root_count = 0

func _run(_dir: Vector3, _target: Vector3) -> void:
	# ---- húc ----
	_face(_target_pos())
	_anim("antler_swipe")
	if not await _wait(horn_hit_time):
		return
	var d := _dir_to(_target_pos())
	var front := s.global_position + d * _m(horn_dist)
	var slash := _fx("ART-SLASH", front, horn_slash_scale, _is_left(d))
	if slash:
		slash.no_depth_test = true
	AudioManager.play_at(&"stag_hit_impact_close", front)
	if _blast(front, _m(horn_radius), horn_power, horn_knockback) > 0:
		_shake(4.0)
	if not await _wait(horn_recover):
		return
	# ---- giậm (StagRootStompSkill, root_count = 0) ----
	await super._run(_dir, _target)
