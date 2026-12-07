# res://npc/core/states/talk.gd
extends NPCState

## Đứng lại, quay về người nói chuyện. Thoát khi NPCCharacter.end_talk() được gọi
## (tự động khi DialogManager phát dialog_ended cho timeline của NPC này).

func _enter() -> void:
	var n := npc()
	n.stop_moving()
	n.play(n.anim_idle)
	if n.talk_partner:
		n.face_direction(n.talk_partner.global_position - n.global_position, true)

func _update(_delta: float) -> void:
	npc().stop_moving()
