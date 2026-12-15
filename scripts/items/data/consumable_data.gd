class_name ConsumableData
extends ItemData

## Vật phẩm tiêu hao dùng được (bình máu, bình mana…).
## Tạo .tres trong res://resources/items/consumables/ rồi chọn script này.
## Dùng qua ItemUse.use() — từ túi đồ hoặc 2 ô dùng nhanh Q / E trên HUD.

@export_group("Hiệu ứng khi dùng")
## Lượng máu hồi ngay khi dùng.
@export var heal_health := 0.0
## Lượng mana hồi ngay khi dùng.
@export var restore_mana := 0.0
## Thời gian hồi (giây). Các món cùng cooldown_group dùng chung thời gian hồi.
@export var cooldown := 1.0
@export var cooldown_group: StringName = &"potion"


func _init() -> void:
	category = Category.CONSUMABLE
