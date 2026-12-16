class_name StagFrenzyThornSkill
extends StagRootStompSkill

## GĐ3 · Rừng Gai Cuồng Nộ (chiêu đặc biệt, frenzy của artifact): pulse_count nhịp, mỗi nhịp diễn
## root_summon, sau pulse_windup giây rung màn hình rồi line_count đường rễ tỏa đều từ boss (đường đầu
## nhắm người chơi, mỗi nhịp xoay thêm pulse_turn rad). Mỗi đường: một tia bay từ miệng tới cuối đường
## (thornLine) + roots_per_line rễ gai cách nhau root_step m, rễ càng xa báo càng lâu
## (root_tele_base + i × root_tele_step) rồi trồi lên. Trúng bị Quấn (bind_status); mỗi nhịp trúng tối đa 1 lần.
## Sát thương mỗi rễ = power của tres. Tia bay và _wait_free kế thừa từ StagRootStompSkill.

@export var pulse_count := 3
@export var pulse_windup := 0.35
@export var pulse_gap := 0.75
@export var pulse_turn := 0.52
@export var line_count := 6
@export var line_len := 8.0
@export var roots_per_line := 12
@export var root_start := 1.5
@export var root_step := 0.7
@export var root_tele_base := 0.45
@export var root_tele_step := 0.035
## Quấn khi trúng (root.tres: khóa di chuyển).
@export var bind_status: StatusData
## Sheet ART-THORN mở đầu bằng 0,1 s vết nứt báo; phần báo dài hơn giữ khung đầu.
const THORN_LEAD := 0.1

func _init() -> void:
	bolt_arc_px = 18.0
	bolt_scale = 1.3
	bolt_hit_scale = 0.6
	root_scale = 1.25          # artifact sc .75 so với sheet vẽ ở sc .6
	root_hit_radius = 0.615    # .42 × .75 + .3
	root_hit_window = 0.2
	after_wait = 0.6

func _run(_dir: Vector3, _target: Vector3) -> void:
	for p in pulse_count:
		_face(_target_pos())
		_anim("root_summon")
		if not await _wait(pulse_windup):
			return
		_shake(3.0)
		var aim := _dir_to(_target_pos())
		var grp := {"hit": false}
		var origin := _ground(s.global_position)
		for l in line_count:
			var d := _rot(aim, p * pulse_turn + TAU * l / line_count)
			_bolt(_mouth_pos(), origin + d * _m(line_len), 0.2 + line_len * 0.07)
			for i in roots_per_line:
				var pos := origin + d * _m(root_start + i * root_step)
				_thorn(pos, root_tele_base + i * root_tele_step, grp)
		if p < pulse_count - 1 and not await _wait(pulse_gap):
			return
	await _wait(after_wait)

## Một rễ gai: giữ khung vết nứt tới khi còn THORN_LEAD giây, rồi chạy sheet; trúng trong root_hit_window.
## dmg < 0: dùng power của tres.
func _thorn(pos: Vector3, tele: float, grp: Dictionary, dmg := -1.0) -> void:
	var spr := StagFx.spawn_pooled(world(), "ART-THORN", _phase(), pos, _px(root_scale), randf() < 0.5)
	var tok := StagFx.token(spr)
	if spr:
		spr.frame = 0
		spr.speed_scale = 0.0
	if not await _wait_free(maxf(tele - THORN_LEAD, 0.0)):
		StagFx.release(spr, tok)
		return
	if StagFx.is_live(spr, tok):
		spr.speed_scale = 1.0
	if not await _wait_free(minf(tele, THORN_LEAD)):
		return
	var statuses: Array[StatusData] = []
	if bind_status:
		statuses.append(bind_status)
	var left := root_hit_window
	while left > 0.0 and not grp["hit"]:
		if _blast(pos, _m(root_hit_radius), data.get_power(_level) if dmg < 0.0 else dmg, 0.0, statuses) > 0:
			grp["hit"] = true
			return
		await get_tree().physics_frame
		if not _alive():
			return
		left -= get_physics_process_delta_time()
