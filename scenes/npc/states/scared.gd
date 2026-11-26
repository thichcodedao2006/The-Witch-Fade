extends NPCState

## Đứng tại chỗ run sợ cho tới khi NPCCharacter.is_scared() hết đúng.
## Khác Flee: không chạy đi, vẫn nói chuyện được (thoại "cứu với").

func _enter() -> void:
	var n := npc()
	n.stop_moving()
	n.play(n.anim_scared)

func _update(_delta: float) -> void:
	var n := npc()
	n.stop_moving()
	if not n.is_scared():
		change_state(fsm.states.idle)
		return
	# Có threat_area thì quay mặt về con quái gần nhất; không có thì giữ hướng đặt trong Editor.
	var threat := n.nearest_threat() if n.has_threat() else null
	if threat:
		n.face_direction(threat.global_position - n.global_position)
