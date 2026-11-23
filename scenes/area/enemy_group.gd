class_name EnemyGroup
extends Node3D

## Một nhóm quái đặt sẵn trong map, tính theo NHÓM chứ không theo loài:
## "bầy Ong đang vây thương đội" khác với "5 con Ong bất kỳ".
## Thả quái làm con của node này.

## Counter cộng mỗi lần một con trong nhóm chết. Nhật ký đọc để hiện 3/5.
@export var progress_counter := ""
## Cờ bật khi sạch nhóm. Lời thoại NPC đọc cờ này để đổi câu.
@export var cleared_flag := ""

@export_group("Đàn")
## Một con phát hiện người chơi (hoặc bị đánh) thì cả nhóm cùng đuổi.
@export var shared_aggro := false
## Mọi con lấy vị trí node này làm nhà: cùng bay lòng vòng trong một vùng,
## cùng giới hạn leash, cùng quay về một chỗ. Bán kính lấy từ EnemyData.wander_radius.
@export var shared_home := false

var _alive: Array[Node] = []

func _ready() -> void:
	if cleared_flag != "" and WorldState.is_set(cleared_flag):
		queue_free()                     # ván trước đã dọn sạch nhóm này
		return
	for child in find_children("*", "EnemyCharacter", true, false):
		_alive.append(child)
	for n in _alive:
		var e := n as EnemyCharacter
		if shared_home:
			e.home_position = global_position   # _ready() của con đã chạy trước, ghi đè ở đây
		if shared_aggro:
			e.alerted.connect(_on_member_alerted)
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
		
func _on_member_alerted(new_target: Node3D) -> void:
	for n in _alive:
		if is_instance_valid(n):
			(n as EnemyCharacter).alert(new_target)
