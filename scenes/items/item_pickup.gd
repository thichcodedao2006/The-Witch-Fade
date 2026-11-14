extends Node
class_name ItemPickup

## Vật phẩm đặt sẵn trong map, nhặt bằng phím tương tác.
## Nhặt rồi thì biến mất vĩnh viễn nhờ cờ WorldState (sống sót qua đổi map và save).

@export var item_id: StringName = &""
@export var amount: int = 1
@export var pickup_flag := ""

@export_group("Node trong scene")
@export var interactable: Interactable

func _ready() -> void:
	if pickup_flag == "":
		pickup_flag = "pickup." + String(get_path()).md5_text().left(12)
	if WorldState.is_set(pickup_flag):
		queue_free()
		return
	if interactable:
		interactable.interacted.connect(_on_interacted)

func _on_interacted(by: Node3D) -> void:
	var inv := ItemInventory.of_player(get_tree())
	if inv == null:
		return
	if inv.add(item_id, amount) <= 0:
		return
	WorldState.set_flag(pickup_flag, true)
	EventBus.interact_prompt_hidden.emit()
	queue_free()
