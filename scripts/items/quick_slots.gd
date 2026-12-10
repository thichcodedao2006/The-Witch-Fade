class_name QuickSlots
extends RefCounted

## 2 ô dùng nhanh vật phẩm (phím Q / E). Lưu id vật phẩm trong WorldState
## ("hud.quickslot.0" / "hud.quickslot.1") nên tự được ghi vào file save.
## Đổi ô → WorldState phát EventBus.flag_changed, các TWFQuickItemSlot tự vẽ lại.

const COUNT := 2
const FLAG_PREFIX := "hud.quickslot."
## Input action dùng từng ô.
const ACTIONS: Array[StringName] = [&"item_1", &"item_2"]


static func get_id(index: int) -> StringName:
	return StringName(String(WorldState.get_flag(FLAG_PREFIX + str(index), "")))


static func set_id(index: int, id: StringName) -> void:
	if index < 0 or index >= COUNT:
		return
	WorldState.set_flag(FLAG_PREFIX + str(index), String(id))


## Gán vật phẩm vào ô. Nếu món đó đang ở ô khác thì đổi chỗ 2 ô.
static func assign(index: int, id: StringName) -> void:
	if index < 0 or index >= COUNT or id == &"":
		return
	var old := get_id(index)
	for i in COUNT:
		if i != index and get_id(i) == id:
			set_id(i, old)
	set_id(index, id)


static func is_quick_flag(flag: String) -> bool:
	return flag.begins_with(FLAG_PREFIX)
