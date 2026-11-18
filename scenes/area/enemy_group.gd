class_name EnemyGroup
extends Node3D

## Một nhóm quái đặt sẵn trong map, tính theo NHÓM chứ không theo loài:
## "bầy Ong đang vây thương đội" khác với "5 con Ong bất kỳ".
## Thả quái làm con của node này.

## Counter cộng mỗi lần một con trong nhóm chết. Nhật ký đọc để hiện 3/5.
@export var progress_counter := ""
## Cờ bật khi sạch nhóm. Lời thoại NPC đọc cờ này để đổi câu.
@export var cleared_flag := ""

var _alive: Array[Node] = []

func _ready() -> void:
	if cleared_flag != "" and WorldState.is_set(cleared_flag):
		queue_free()                     # ván trước đã dọn sạch nhóm này
		return
	for child in find_children("*", "EnemyCharacter", true, false):
		_alive.append(child)
	EventBus.entity_died.connect(_on_entity_died)
	if _alive.is_empty():
		_clear()

func _on_entity_died(entity: Node, _killer: Node) -> void:
	if not _alive.has(entity):
		return                           # quái của nhóm khác, hoặc Player
	_alive.erase(entity)
	if progress_counter != "":
		WorldState.add_counter(progress_counter)
	if _alive.is_empty():
		_clear()

func _clear() -> void:
	if cleared_flag != "":
		WorldState.set_flag(cleared_flag, true)
