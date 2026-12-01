class_name EquipmentData
extends ItemData

## Một món trang bị (mũ, giáp, găng, giày, nhẫn, dây chuyền).
## Tạo file .tres trong res://resources/items/ rồi chọn script này; category để EQUIPMENT.

enum Slot { HEAD, CHEST, GLOVES, BOOTS, RING, AMULET }

## Khoá chuỗi của từng ô – UI dùng để chọn icon / tên ô.
const SLOT_KEYS := ["head", "chest", "gloves", "boots", "ring", "amulet"]
const SLOT_NAMES := ["Mũ", "Giáp", "Găng", "Giày", "Nhẫn", "Dây chuyền"]
const RARITY_KEYS := ["common", "rare", "epic", "legendary"]

@export_group("Trang bị")
@export var slot: Slot = Slot.HEAD
@export var rarity: Constants.Rarity = Constants.Rarity.COMMON
@export_range(1, 99) var item_level := 1
## Cấp nhân vật tối thiểu để mặc.
@export_range(1, 99) var required_level := 1
## Số lần đã nâng cấp (+1, +2…), chỉ để hiển thị.
@export_range(0, 10) var upgrade := 0
## Chỉ số cộng thêm khi mặc. Dùng StatModifier (FLAT / PERCENT_ADD / MULTIPLY).
@export var modifiers: Array[StatModifier] = []

func _init() -> void:
	category = Category.EQUIPMENT
	max_stack = 1

func slot_key() -> String:
	return SLOT_KEYS[slot]

func rarity_key() -> String:
	return RARITY_KEYS[clampi(rarity, 0, RARITY_KEYS.size() - 1)]
