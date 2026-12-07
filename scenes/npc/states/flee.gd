# res://npc/core/states/flee.gd
extends NPCState

## Chạy xa khỏi quái cho tới khi đủ xa và hết quái trong tầm đủ lâu.
## - Hướng chạy = hướng thoát trung bình khỏi MỌI quái trong tầm.
## - Chống giật: hướng chạy chỉ tính lại mỗi repath_interval giây và xoay dần tới đó (turn_speed),
##   không bám theo từng chuyển động nhỏ của quái.
## - Vùng an toàn có biên safe_margin: đã đứng thở thì quái phải lại gần hơn hẳn mới chạy tiếp.
## - Không chạy quá flee_leash quanh nhà.
## - Bị vây nhiều phía hoặc bị dồn vào góc → co rúm tại chỗ, đứng im, giữ nguyên hướng mặt.
## Không nói chuyện được trong lúc sợ.

## Bao lâu tính lại hướng chạy một lần (giây).
@export var repath_interval := 0.35
## Độ nhanh xoay hướng chạy về hướng mới (càng lớn càng gắt).
@export var turn_speed := 5.0
## Đang đứng thở: quái phải vào gần hơn flee_safe_distance - safe_margin mới chạy tiếp (mét).
@export var safe_margin := 1.5

var _calm := 0.0
var _calming := false
var _dir := Vector3.ZERO
var _target_dir := Vector3.ZERO
var _repath_left := 0.0
var _cower_left := 0.0

func _enter() -> void:
	_calm = 0.0
	_calming = false
	_cower_left = 0.0
	_repath_left = 0.0
	_dir = Vector3.ZERO
	if npc().interactable:
		npc().interactable.enabled = false
	npc().play(npc().anim_run)

func _exit() -> void:
	if npc().interactable:
		npc().interactable.enabled = true

func _update(delta: float) -> void:
	var n := npc()
	var d := n.data
	var threat := n.nearest_threat() if n.has_threat() else null

	# Đang co rúm: đứng im, không xoay, hết giờ mới xét lại
	if _cower_left > 0.0:
		_cower_left -= delta
		n.stop_moving()
		if _cower_left > 0.0:
			return
		_repath_left = 0.0                       # đứng dậy: tính hướng chạy mới ngay

	# Đủ xa: đứng thở (có biên để không nhảy qua lại giữa chạy và đứng)
	var dist := n.flat_distance(threat.global_position) if threat else INF
	if _calming:
		_calming = dist >= d.flee_safe_distance - safe_margin
	else:
		_calming = dist > d.flee_safe_distance
	if _calming:
		_calm += delta
		n.stop_moving()
		n.play(n.anim_idle)
		if _calm >= d.calm_time:
			change_state(fsm.states.follow if n.is_following() else fsm.states.returnhome)
		return
	_calm = 0.0

	# Bị vây nhiều phía → co rúm
	if _is_surrounded(n, d):
		_start_cower(n, d)
		return

	# Hướng chạy: tính lại theo nhịp, xoay dần tới đó
	_repath_left -= delta
	if _repath_left <= 0.0 or _dir == Vector3.ZERO:
		_repath_left = repath_interval
		_target_dir = _flee_direction(n, d)
		if _dir == Vector3.ZERO:
			_dir = _target_dir
	var blended := _dir.lerp(_target_dir, minf(1.0, turn_speed * delta))
	_dir = blended.normalized() if blended.length() > 0.05 else _target_dir

	n.move_to_point(n.global_position + _dir * 3.0, d.run_speed, 0.0)

	# Mọi hướng đều tắc (LandNPC dò không ra đường) = bị dồn vào góc → co rúm
	if n.is_path_blocked():
		if d.cower_when_surrounded:
			_start_cower(n, d)
			return
		_target_dir = _dir.rotated(Vector3.UP, PI * 0.5)
		_dir = _target_dir
		_repath_left = repath_interval           # giữ hướng mới một nhịp, không bẻ lại ngay
		n.move_to_point(n.global_position + _dir * 3.0, d.run_speed, 0.0)
	n.play(n.anim_run)

## Hướng thoát khỏi đàn quái, bẻ về phía nhà nếu đã chạy quá flee_leash.
func _flee_direction(n: NPCCharacter, d: NPCData) -> Vector3:
	var esc := n.escape_vector()
	var dir := esc.normalized() if esc.length() > 0.01 else (_dir if _dir != Vector3.ZERO else Vector3.FORWARD)
	if d.flee_leash > 0.0:
		var to_home := n.home_position - n.global_position
		to_home.y = 0.0
		var over := to_home.length() - d.flee_leash
		if over > 0.0:
			dir = (dir + to_home.normalized() * (1.0 + over)).normalized()
	return dir

func _is_surrounded(n: NPCCharacter, d: NPCData) -> bool:
	if not d.cower_when_surrounded or n.threat_count() < d.surround_min_threats:
		return false
	return n.escape_vector().length() < d.surround_threshold

## Co rúm: đứng im tại chỗ, GIỮ NGUYÊN hướng mặt đang có (không quay về phía quái).
func _start_cower(n: NPCCharacter, d: NPCData) -> void:
	_cower_left = d.cower_time
	n.stop_moving()
	n.play(n.anim_scared)
