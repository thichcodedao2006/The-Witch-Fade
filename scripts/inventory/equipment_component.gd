class_name EquipmentComponent
extends Node

## Trang bị đang mặc của nhân vật (6 ô). Món trang bị vẫn nằm trong ItemInventory;
## component này chỉ ghi nhớ món nào đang mặc ở ô nào và cộng chỉ số qua StatsComponent.
## Lưu JSON qua SaveManager (group saveable).

signal equipment_changed(slot: EquipmentData.Slot, item: EquipmentData)

@export var stats: StatsComponent
@export var inventory: ItemInventory

var _equipped: Dictionary = {}          # int (Slot) -> StringName (item id)

func _ready() -> void:
	add_to_group(Constants.Groups.SAVEABLE)
	if stats == null:
		push_warning("EquipmentComponent: chưa gán 'stats' – trang bị sẽ không cộng chỉ số")
	if inventory == null:
		push_warning("EquipmentComponent: chưa gán 'inventory'")

func get_equipped(slot: EquipmentData.Slot) -> EquipmentData:
	var id: StringName = _equipped.get(int(slot), &"")
	return ItemDB.get_item(id) as EquipmentData if id != &"" else null

func is_equipped(id: StringName) -> bool:
	return _equipped.values().has(id)

## Mặc món có id. Trả về &"" nếu được, hoặc lý do: not_equipment | not_owned.
func equip(id: StringName) -> StringName:
	var data := ItemDB.get_item(id) as EquipmentData
	if data == null:
		return &"not_equipment"
	if inventory and not inventory.has(id):
		return &"not_owned"
	_equipped[int(data.slot)] = id
	_apply(data.slot)
	equipment_changed.emit(data.slot, data)
	return &""

func unequip(slot: EquipmentData.Slot) -> void:
	if not _equipped.has(int(slot)):
		return
	_equipped.erase(int(slot))
	_apply(slot)
	equipment_changed.emit(slot, null)

func _source(slot: EquipmentData.Slot) -> StringName:
	return StringName("equip_%d" % slot)

func _apply(slot: EquipmentData.Slot) -> void:
	if stats == null:
		return
	stats.remove_by_source(_source(slot))
	var data := get_equipped(slot)
	if data == null:
		return
	for m in data.modifiers:
		if m:
			stats.add_modifier_resource(m, _source(slot))

# ---------- Lưu game ----------

func get_save_key() -> String:
	return "player_equipment"

func get_save_data() -> Dictionary:
	var out := {}
	for slot in _equipped:
		out[str(slot)] = String(_equipped[slot])
	return out

func load_save_data(saved: Dictionary) -> void:
	for slot in _equipped.keys():
		_equipped.erase(slot)
		_apply(slot)
	for key in saved:
		_equipped[int(key)] = StringName(saved[key])
		_apply(int(key) as EquipmentData.Slot)
