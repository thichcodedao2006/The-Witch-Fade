# res://dialogue/npc_dialogue.gd
class_name NPCDialog
extends Resource

## Một hội thoại của NPC và điều kiện để nó được dùng.

## Tên timeline trong Dialogic (vd. "chief_intro").
@export var timeline := ""
## Phải có đủ các cờ này (WorldState).
@export var require_flags: Array[String] = []
## Không được có cờ nào trong danh sách này.
@export var forbid_flags: Array[String] = []
## Nhiều hội thoại cùng thỏa điều kiện: chọn cái cao nhất.
@export var priority := 0

func is_available() -> bool:
	for f in require_flags:
		if not WorldState.is_set(f):
			return false
	for f in forbid_flags:
		if WorldState.is_set(f):
			return false
	return true
