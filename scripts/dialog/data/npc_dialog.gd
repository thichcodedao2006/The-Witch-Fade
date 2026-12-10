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
## Khác NONE → NPC hiện dấu "!" trên đầu khi đây là hội thoại NPC sẽ nói tiếp theo.
## NEW_QUEST / TURN_IN chỉ để phân loại khi đọc dữ liệu — trong game đều là cùng một dấu "!".
enum Marker { NONE, NEW_QUEST, TURN_IN }
@export var marker: Marker = Marker.NONE
## Nhiệm vụ mà hội thoại này thuộc về. Khi quest đó đang được theo dõi và hội thoại dùng được,
## NPC có chấm đỏ trên minimap / bản đồ (đi trả nhiệm vụ, đi báo cáo…).
@export var quest_id: StringName = &""

func is_available() -> bool:
	for f in require_flags:
		if not WorldState.is_set(f):
			return false
	for f in forbid_flags:
		if WorldState.is_set(f):
			return false
	return true
