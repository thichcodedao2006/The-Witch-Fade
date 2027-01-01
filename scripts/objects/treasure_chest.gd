class_name TreasureChest
extends Node3D

## Rương kho báu: bấm tương tác thì nắp bật lên, mọi thứ trong contents bay vào túi. Mở rồi thì mở mãi.

@export var contents: Dictionary[StringName, int] = {}
## Cờ "đã mở". Trống: dùng đường dẫn node (đổi tên node là mất).
@export var opened_flag := ""
@export var open_angle := -110.0
@export var open_time := 0.45

@export_group("Node trong scene")
@export var lid: Node3D
@export var interactable: Interactable

func _ready() -> void:
	if opened_flag == "":
		opened_flag = "chest." + String(get_path()).md5_text().left(12)
	interactable.interacted.connect(_on_interacted)
	if WorldState.is_set(opened_flag):
		interactable.enabled = false
		lid.rotation_degrees.x = open_angle

func _on_interacted(by: Node3D) -> void:
	var inv := ItemInventory.of_player(get_tree())
	if inv == null:
		return
	interactable.enabled = false
	interactable.hide_interact()
	WorldState.set_flag(opened_flag, true)
	for id in contents:                              # trao ngay, hiệu ứng chỉ để nhìn
		inv.add(id, contents[id])
	var tw := create_tween()
	tw.tween_property(lid, "rotation_degrees:x", open_angle, open_time).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	for id in contents:
		tw.tween_callback(ItemFlyVfx.collect.bind(get_parent(), id, global_position + Vector3.UP * 0.6, by))
		tw.tween_interval(0.12)
