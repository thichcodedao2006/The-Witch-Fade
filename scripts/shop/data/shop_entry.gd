class_name ShopEntry
extends Resource

## Một mặt hàng bày bán trong cửa hàng (trang bị hoặc vật phẩm tiêu hao).
## Gán vào mảng entries của ShopData trong Inspector.

@export var item: ItemData
## Giá mua riêng tại shop này (vàng). Để -1 để lấy tự động theo item.value.
@export var price_override: int = -1
## Số lượng tồn kho tối đa của món này tại shop.
## Mặc định = 1 (trang bị độc nhất: mua xong báo "Đã sở hữu").
## Đặt -1 cho hàng bán vô hạn (vd. vật phẩm tiêu hao).
@export var stock: int = 1
## Các cờ WorldState cần bật mới bày bán món này (để trống = mở sẵn từ đầu).
@export var require_flags: Array[String] = []


func get_price() -> int:
	if price_override >= 0:
		return price_override
	return maxi(0, item.value) if item else 0


func is_infinite_stock() -> bool:
	return stock < 0


func is_unlocked() -> bool:
	for f in require_flags:
		if f != "" and not WorldState.is_set(f):
			return false
	return true
