# res://npc/core/states/flee.gd
extends NPCState

## Chạy xa khỏi quái cho tới khi đủ xa và hết quái trong tầm đủ lâu.
## - Hướng chạy = hướng thoát trung bình khỏi MỌI quái trong tầm (không giật theo con gần nhất).
## - Không chạy quá flee_leash quanh nhà.
## - Bị vây nhiều phía hoặc bị dồn vào góc → co rúm tại chỗ ít nhất cower_time giây rồi xét lại.
## Không nói chuyện được trong lúc sợ.

var _calm := 0.0
var _dir := Vector3.ZERO
var _cower_left := 0.0

func _enter() -> void:
	_calm = 0.0
	_cower_left = 0.0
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

	# Đang co rúm: đứng yên, không xoay, tới hết giờ mới xét lại
	if _cower_left > 0.0:
		_cower_left -= delta
		n.stop_moving()
		n.play(n.anim_scared)
		if _cower_left > 0.0:
			return

	# Hết quái hoặc đã đủ xa: đứng thở, đủ lâu thì về nhà / đi theo
	if threat == null or n.flat_distance(threat.global_position) > d.flee_safe_distance:
		_calm += delta
		n.stop_moving()
		n.play(n.anim_idle)
		if _calm >= d.calm_time:
			change_state(fsm.states.follow if n.is_following() else fsm.states.returnhome)
		return
	_calm = 0.0

	# Bị vây nhiều phía → co rúm
	if _is_surrounded(n, d):
		_start_cower(n, d, threat)
		return

	var esc := n.escape_vector()
	_dir = esc.normalized() if esc.length() > 0.01 else Vector3.FORWARD

	# Không chạy quá xa nhà: ra ngoài vùng cho phép thì bẻ hướng chạy về phía nhà
	if d.flee_leash > 0.0:
		var to_home := n.home_position - n.global_position
		to_home.y = 0.0
		var over := to_home.length() - d.flee_leash
		if over > 0.0:
			_dir = (_dir + to_home.normalized() * (1.0 + over)).normalized()

	n.move_to_point(n.global_position + _dir * 3.0, d.run_speed, 0.0)

	# Mọi hướng đều tắc (LandNPC dò không ra đường) = bị dồn vào góc → co rúm
	if n.is_path_blocked():
		if d.cower_when_surrounded:
			_start_cower(n, d, threat)
			return
		_dir = _dir.rotated(Vector3.UP, PI * 0.5)
		n.move_to_point(n.global_position + _dir * 3.0, d.run_speed, 0.0)
	n.play(n.anim_run)

func _is_surrounded(n: NPCCharacter, d: NPCData) -> bool:
	if not d.cower_when_surrounded or n.threat_count() < d.surround_min_threats:
		return false
	return n.escape_vector().length() < d.surround_threshold

func _start_cower(n: NPCCharacter, d: NPCData, threat: Node3D) -> void:
	_cower_left = d.cower_time
	n.stop_moving()
	# Quay mặt về con gần nhất MỘT lần lúc bắt đầu, sau đó giữ nguyên để khỏi lắc
	if threat:
		n.face_direction(threat.global_position - n.global_position)
	n.play(n.anim_scared)
