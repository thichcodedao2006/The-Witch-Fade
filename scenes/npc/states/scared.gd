extends NPCState

## Đứng tại chỗ run sợ cho tới khi NPCCharacter.is_scared() hết đúng.
## Khác Flee: không chạy đi, vẫn nói chuyện được (thoại "cứu với").
## Đứng im, giữ hướng đặt trong Editor (không xoay theo quái).

## Bật: lúc bắt đầu sợ thì quay về con quái gần nhất MỘT lần, sau đó giữ nguyên.
@export var face_threat_on_enter := false

func _enter() -> void:
	var n := npc()
	n.stop_moving()
	if face_threat_on_enter:
		var threat := n.nearest_threat() if n.has_threat() else null
		if threat:
			n.face_direction(threat.global_position - n.global_position, true)
	n.play(n.anim_scared)

func _update(_delta: float) -> void:
	var n := npc()
	n.stop_moving()
	if not n.is_scared():
		change_state(fsm.states.idle)
