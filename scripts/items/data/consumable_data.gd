class_name ConsumableData
extends ItemData

## Vật phẩm tiêu hao dùng được (bình máu, bình mana, món ăn…).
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

@export_group("Món ăn")
## Hồi dần trong bao nhiêu giây. 0 = hồi ngay như bình thuốc.
@export var over_seconds := 0.0
## Tăng một chỉ số có thời hạn, vd. DAMAGE_MOC thêm 0.1 (10%) trong 180 giây. 0 = không tăng gì.
@export var buff_stat: Constants.Stat = Constants.Stat.DAMAGE_DEALT
@export var buff_percent := 0.0
@export var buff_seconds := 0.0


func _init() -> void:
	category = Category.CONSUMABLE
