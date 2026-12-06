class_name FishEntry
extends Resource

## Một loài cá trong bảng tỉ lệ câu (FishingPool).
## Liên kết trực tiếp với ItemData trong ItemDB thông qua item_id.

enum Rarity {
	COMMON,
	RARE,
	LEGENDARY,
}

@export var item_id: StringName = &""
@export var rarity: Rarity = Rarity.COMMON
@export_range(0.1, 100.0, 0.1) var weight: float = 20.0

@export_group("Minigame")
## Cửa sổ phản xạ (giây) khi hiện dấu "!" cá cắn câu.
@export_range(0.4, 3.0, 0.05) var bite_window: float = 1.25
## Số nhịp kéo trúng cần thiết để bắt được cá.
@export_range(1, 5, 1) var reel_hits_required: int = 1
## Độ rộng vùng xanh trên thanh kéo (tỉ lệ 0..1).
@export_range(0.08, 0.45, 0.01) var zone_width: float = 0.24
## Tốc độ chạy của con trỏ (số lần đi hết thanh / giây).
@export_range(0.4, 2.5, 0.05) var cursor_speed: float = 0.85


func get_rarity_label() -> String:
	match rarity:
		Rarity.COMMON:
			return "Thường"
		Rarity.RARE:
			return "Hiếm"
		Rarity.LEGENDARY:
			return "Cực hiếm"
	return "Thường"


func get_rarity_color() -> Color:
	match rarity:
		Rarity.COMMON:
			return Color(0.92, 0.89, 0.78, 1.0)
		Rarity.RARE:
			return Color(0.55, 0.84, 1.0, 1.0)
		Rarity.LEGENDARY:
			return Color(0.45, 0.98, 0.72, 1.0)
	return Color.WHITE
