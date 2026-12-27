class_name FishBuyerData
extends Resource

## Sạp thu mua cá: mua những loài nào, mua mấy con giá đủ, sau đó trả còn bao nhiêu.
## Giá đủ của mỗi con là ItemData.value. Số chỗ giá đủ đã dùng lưu trong WorldState nên theo cùng file lưu.

@export var stall_id: StringName = &"fish_stall"
@export var stall_name := "Sạp Thu Mua Cá"
## Các loài sạp mua (dùng chung bảng cá của điểm câu).
@export var pool: FishingPool

@export_group("Giá")
## Số con được mua giá đủ. Giao diện có sẵn 10 vạch.
@export_range(1, 10) var full_price_slots := 10
## Hết chỗ giá đủ thì trả bao nhiêu phần giá (làm tròn xuống).
@export_range(0.0, 1.0, 0.05) var low_price_share := 0.5
## Chơi bao nhiêu giây thì sạp trống thêm một chỗ giá đủ.
@export_range(1.0, 3600.0, 1.0) var slot_refill_seconds := 120.0


func low_price(price: int) -> int:
	return floori(price * low_price_share)


func slots_used() -> int:
	return clampi(int(WorldState.get_flag(_used_flag(), 0)), 0, full_price_slots)


func slots_left() -> int:
	return full_price_slots - slots_used()


func use_slots(count: int) -> void:
	WorldState.set_flag(_used_flag(), mini(full_price_slots, slots_used() + maxi(0, count)))


func free_slot() -> void:
	WorldState.set_flag(_used_flag(), maxi(0, slots_used() - 1))


## Tiền nhận khi bán `count` con cùng loài lúc sạp còn `slots` chỗ giá đủ.
static func quote(price: int, low: int, count: int, slots: int) -> int:
	var full := clampi(slots, 0, count)
	return full * price + (count - full) * low


## Bán hết một lượt: chỗ giá đủ dành cho loài đứng trước, nên gọi với danh sách xếp cá đắt trước.
## entries: [{ price, low_price, free, … }]. Trả về [{ entry, count, gold }], bỏ loài không bán được con nào.
static func plan_all(entries: Array, slots: int) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for e: Dictionary in entries:
		var count := int(e.free)
		if count <= 0:
			continue
		out.append({"entry": e, "count": count, "gold": quote(e.price, e.low_price, count, slots)})
		slots = maxi(0, slots - count)
	return out


func _used_flag() -> String:
	return "shop.%s.full_price_used" % stall_id
