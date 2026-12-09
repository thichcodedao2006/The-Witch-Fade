class_name ShopData
extends Resource

## Dữ liệu danh mục hàng của một cửa hàng (dùng lại được cho mọi shop trong game).
## Tồn kho đã mua lưu qua WorldState theo khoá "shop.<shop_id>.bought.<item_id>".

@export var shop_id: StringName = &""
@export var shop_name := "Tiệm Trang Bị"
@export var entries: Array[ShopEntry] = []


func _bought_flag(item_id: StringName) -> String:
	var sid := String(shop_id) if shop_id != &"" else "default"
	return "shop.%s.bought.%s" % [sid, String(item_id)]


func get_bought_count(item_id: StringName) -> int:
	if item_id == &"":
		return 0
	return int(WorldState.get_flag(_bought_flag(item_id), 0))


## Số lượng còn lại của một mặt hàng (-1 = vô hạn, 0 = đã hết / đã sở hữu).
func get_remaining_stock(entry: ShopEntry) -> int:
	if entry == null or entry.item == null:
		return 0
	if entry.is_infinite_stock():
		return -1
	return maxi(0, entry.stock - get_bought_count(entry.item.id))


func record_purchase(item_id: StringName, count := 1) -> void:
	if item_id == &"" or count <= 0:
		return
	WorldState.add_counter(_bought_flag(item_id), count)


func find_entry(item_id: StringName) -> ShopEntry:
	for entry in entries:
		if entry and entry.item and entry.item.id == item_id:
			return entry
	return null
