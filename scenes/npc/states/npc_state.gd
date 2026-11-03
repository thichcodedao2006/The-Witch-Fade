# res://npc/core/states/npc_state.gd
class_name NPCState
extends FSMState

## Lớp gốc state của NPC: lối tắt tới thân NPC và kiểm tra chung.

func npc() -> NPCCharacter:
	return obj as NPCCharacter

## Gọi ở đầu mọi state (trừ Flee, Talk): có quái thì bỏ chạy. Trả về true nếu đã chuyển state.
func check_flee() -> bool:
	if npc().should_flee() and fsm.states.has("flee"):
		change_state(fsm.states.flee)
		return true
	return false
