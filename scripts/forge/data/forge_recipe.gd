class_name ForgeRecipe
extends Resource

## Một món rèn được ở lò rèn. Gán vào ForgeData.recipes.

@export var item: EquipmentData
## Có vật phẩm này trong túi thì món mới hiện trong lò rèn. Rèn không làm mất bản thiết kế.
@export var blueprint: ItemData
## id nguyên liệu -> số lượng.
@export var materials: Dictionary[StringName, int] = {}
## Phí rèn (vàng).
@export var fee := 0

func is_known(inv: ItemInventory) -> bool:
	return inv.has(blueprint.id)

## Mỗi món chỉ rèn một lần: không mặc được hai món cùng tên.
func can_craft(inv: ItemInventory) -> bool:
	return is_known(inv) and not inv.has(item.id) and inv.can_afford(fee) \
		and materials.keys().all(func(id: StringName) -> bool: return inv.has(id, materials[id]))

## Trừ nguyên liệu và vàng, thêm thành phẩm. false: chưa đủ điều kiện, không trừ gì.
func craft(inv: ItemInventory) -> bool:
	if not can_craft(inv):
		return false
	inv.spend_gold(fee)
	for id in materials:
		inv.remove(id, materials[id])
	inv.add(item.id)
	return true
