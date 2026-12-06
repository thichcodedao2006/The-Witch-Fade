class_name FishEntry
extends Resource

## Một loài cá trong bảng tỉ lệ câu (FishingPool).
## Liên kết trực tiếp với ItemData trong ItemDB thông qua item_id.
## Độ khó minigame KHÔNG hiển thị cho người chơi — họ tự cảm nhận độ hiếm qua cách câu.

enum Rarity {
	COMMON,
	RARE,
	LEGENDARY,
}

## Bảng độ khó mặc định theo độ hiếm (dùng khi use_rarity_preset = true).
## phases: số phase kéo · zone: độ rộng Target Zone (độ) · time: tổng thời gian kéo (giây)
## fall: hệ số tốc độ rơi của kim · hook: cửa sổ giật cần khi cá cắn (giây)
const RARITY_PRESETS := {
	Rarity.COMMON: {"phases": 1, "zone": 70.0, "time": 20.0, "fall": 1.0, "hook": 4.5},
	Rarity.RARE: {"phases": 1, "zone": 45.0, "time": 20.0, "fall": 1.0, "hook": 4.5},
	Rarity.LEGENDARY: {"phases": 2, "zone": 30.0, "time": 35.0, "fall": 1.2, "hook": 4.5},
}

@export var item_id: StringName = &""
@export var rarity: Rarity = Rarity.COMMON
@export_range(0.1, 100.0, 0.1) var weight: float = 20.0
## Ảnh riêng cho thẻ "Loài mới". Để trống → dùng icon của ItemData.
@export var card_art: Texture2D

@export_group("Minigame")
## Bật: dùng bảng RARITY_PRESETS theo độ hiếm. Tắt: dùng các giá trị tùy chỉnh bên dưới.
@export var use_rarity_preset: bool = true
## Cửa sổ giật cần (giây) khi hiện dấu "!" cá cắn câu.
@export_range(1.0, 8.0, 0.1) var hook_window: float = 4.5
## Số phase kéo. Mỗi phase có thanh tiến trình riêng, Target Zone đổi vị trí sau mỗi phase.
@export_range(1, 3, 1) var phase_count: int = 1
## Độ rộng Target Zone trên vòng Gauge (độ).
@export_range(15.0, 120.0, 1.0) var zone_degrees: float = 70.0
## Tổng thời gian kéo (giây) cho tất cả phase. Hết giờ chưa xong → cá tuột.
@export_range(5.0, 90.0, 0.5) var reel_time_limit: float = 20.0
## Hệ số tốc độ rơi của kim khi ngừng nhấp (1 = mặc định).
@export_range(0.5, 2.5, 0.05) var needle_fall_scale: float = 1.0


func get_hook_window() -> float:
	return float(_preset(&"hook", hook_window))


func get_phase_count() -> int:
	return maxi(1, int(_preset(&"phases", phase_count)))


func get_zone_degrees() -> float:
	return float(_preset(&"zone", zone_degrees))


func get_reel_time_limit() -> float:
	return float(_preset(&"time", reel_time_limit))


func get_needle_fall_scale() -> float:
	return float(_preset(&"fall", needle_fall_scale))


func _preset(key: StringName, custom: Variant) -> Variant:
	if not use_rarity_preset:
		return custom
	var preset: Dictionary = RARITY_PRESETS.get(rarity, {})
	return preset.get(String(key), custom)


func get_rarity_label() -> String:
	match rarity:
		Rarity.COMMON:
			return "Thường"
		Rarity.RARE:
			return "Hiếm"
		Rarity.LEGENDARY:
			return "Cực hiếm"
	return "Thường"


## Số sao hiển thị trên thẻ "Loài mới" (1/2/3).
func get_rarity_stars() -> int:
	return int(rarity) + 1


func get_rarity_color() -> Color:
	match rarity:
		Rarity.COMMON:
			return Color(0.92, 0.89, 0.78, 1.0)
		Rarity.RARE:
			return Color(0.55, 0.84, 1.0, 1.0)
		Rarity.LEGENDARY:
			return Color(0.45, 0.98, 0.72, 1.0)
	return Color.WHITE
