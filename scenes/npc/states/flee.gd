# res://npc/core/states/flee.gd
extends NPCState

## Chạy xa khỏi quái gần nhất cho tới khi đủ xa và hết quái trong tầm đủ lâu.
## Bị chặn thì xoay hướng chạy để không kẹt. Không nói chuyện được trong lúc sợ.

var _calm := 0.0
var _dir := Vector3.ZERO

func _enter() -> void:
	_calm = 0.0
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

	if threat == null or n.flat_distance(threat.global_position) > d.flee_safe_distance:
		_calm += delta
		n.stop_moving()
		n.play(n.anim_idle)
		if _calm >= d.calm_time:
			change_state(fsm.states.follow if n.is_following() else fsm.states.returnhome)
		return

	_calm = 0.0
	var away := n.global_position - threat.global_position
	away.y = 0.0
	_dir = away.normalized() if away.length() > 0.01 else Vector3.FORWARD
	if n.is_path_blocked():
		_dir = _dir.rotated(Vector3.UP, PI * 0.5)    # kẹt: chạy chéo sang bên
	n.move_to_point(n.global_position + _dir * 3.0, d.run_speed, 0.0)
	n.play(n.anim_run)
