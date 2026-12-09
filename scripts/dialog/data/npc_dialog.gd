# res://dialog/npc_dialog.gd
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
## Dấu hiện trên đầu NPC khi hội thoại này là hội thoại NPC sẽ nói tiếp theo.
enum Marker { NONE, NEW_QUEST, TURN_IN }
@export var marker: Marker = Marker.NONE
## Nhiệm vụ mà dấu này nói tới — quyết định màu trên minimap (chính: xanh lá, phụ: vàng).
## Dấu trên đầu NPC luôn dùng QuestIndicator.marker_color.
@export var quest_id: StringName = &""

func is_available() -> bool:
	for f in require_flags:
		if not WorldState.is_set(f):
			return false
	for f in forbid_flags:
		if WorldState.is_set(f):
			return false
	return true
