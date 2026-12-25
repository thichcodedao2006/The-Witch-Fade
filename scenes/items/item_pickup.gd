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
	var item_data := ItemDB.get_item(item_id)
	if item_data != null:
		var spr := get_node_or_null("Sprite3D") as Sprite3D
		if spr != null and item_data.icon != null:
			spr.texture = item_data.icon
		if interactable != null and item_data.display_name != "":
			interactable.prompt_text = "Nhặt " + item_data.display_name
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
	var spr := get_node_or_null("Sprite3D") as Node3D
	if spr != null:
		ItemFlyVfx.collect(get_parent(), item_id, spr.global_position, by)
	queue_free()
