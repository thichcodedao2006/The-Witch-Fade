class_name StagSleepSporeSkill
extends WoodStagSkillBase

## GĐ1 · Bào Tử Ngủ (theo sporeCone() của artifact): vùng hình quạt cone_length phía trước, viền nét đứt
## màu tím + tô tím mờ dần đậm trong tele_time giây; tụ năng lượng ở miệng, 2 vỏ bào tử nảy mầm trong quạt.
## Hết thời gian: phun bào tử từ miệng phủ quạt (lớp phấn mờ tan dần); người chơi còn trong quạt thì Ngủ.

## Màu vùng báo / bào tử tím (C.hex của artifact), dùng cho mọi giai đoạn.
const HEX := Color("#C9A0FF")
## Màu phấn bào tử khi phun: tông tím cho cảm giác gây ngủ (artifact GĐ1 dùng vàng nhạt #E8F5A0).
const SPORE_LIGHT := Color("#E6D2FF")

@export var sleep_status: StatusData
@export var cone_length := 4.8
@export var half_angle := 0.62
@export var tele_time := 1.2
## Thời gian đám phun + lớp phấn tan.
@export var spray_life := 1.2
## Quả cầu tụ ở miệng lớn dần từ charge_from tới charge_to (artifact: .35 → .75).
@export var charge_from := 0.35
@export var charge_to := 0.75
@export var pod_scale := 1.0
@export var after_wait := 0.8

func _run(_dir: Vector3, _target: Vector3) -> void:
	_face(_target_pos())
	_anim("shockwave")
	var d := _dir_to(_target_pos())
	var L := _m(cone_length)
	var origin := s.global_position
	var tele := StagMarker.new()
	world().add_child(tele)
	_spawned.append(tele)
	tele.cone_outline(_ground(origin), d, L, half_angle, HEX, tele_time)
	var charge := _fx_follow_point("CHARGE", &"mouth", charge_to, tele_time)
	if charge:
		charge.no_depth_test = true
		charge.scale = Vector3.ONE * (charge_from / charge_to)
		charge.create_tween().tween_property(charge, "scale", Vector3.ONE, tele_time)
	var pods: Array[Vector3] = [origin + d * _m(2.2), origin + d * _m(3.8)]
	_pod(pods[0], pod_scale)
	_pod(pods[1], pod_scale * 0.8)
	AudioManager.play_at(&"stag_seed_grow_2", pods[0])
	AudioManager.play_at(&"stag_seed_grow_2", pods[1])
	if not await _wait(tele_time):
		return
	_anim("beam")
	_shake(2.0)
	# 2 vỏ bào tử nổ ra cùng lúc phun bào tử.
	AudioManager.play_at(&"stag_seed_explode", pods[0])
	AudioManager.play_at(&"stag_seed_explode", pods[1])
	var haze := StagMarker.new()
	world().add_child(haze)
	haze.cone_outline(_ground(origin), d, L, half_angle, HEX, spray_life, 0.35, 0.0, 0.0)
	StagSporeSpray.spray(world(), _mouth_pos(), _ground(origin), d, L, half_angle,
			SPORE_LIGHT, HEX, s.vfx_pixel_size)
	if _in_cone(origin, d, L):
		var statuses: Array[StatusData] = []
		if sleep_status:
			statuses.append(sleep_status)
		_blast(_target_pos(), 0.6, data.get_power(_level), 0.0, statuses)
	await _wait(after_wait)

## Vỏ bào tử nảy mầm (MHV SPORE): phần nứt đất dán phẳng + phần vỏ / lá / phấn đứng billboard.
func _pod(pos: Vector3, mult: float) -> void:
	_fx_ground_once("ART-SPOREG", pos, mult)
	_fx_once("ART-SPOREA", pos, mult)

func _in_cone(origin: Vector3, d: Vector3, L: float) -> bool:
	if not s.has_valid_target():
		return false
	var p := _flat(_target_pos() - origin)
	var dist := _flat_dist(_target_pos(), origin)
	return dist < L and p.angle_to(d) < half_angle
