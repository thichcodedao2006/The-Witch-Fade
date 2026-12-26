class_name FireFistSkillData
extends SkillData

## HOA-09 Hỏa Quyền: gồng windup giây rồi đấm trong hộp phía trước
## (area_shape LINE: area_size x = tầm, y = bề rộng).
## Nổ tại mục tiêu chính; không trúng ai thì nổ ở cuối tầm.
## Mục tiêu chính nhận power, địch quanh vụ nổ nhận power × secondary_ratio, tất cả cộng Cháy.
## knockback (m/s) tính hướng từ người đấm. Quái Hurt 0,25 s, ma sát 25 → 9.1 ≈ 1,5 m; 11.1 ≈ 2 m.
## Tụ lực (cast_mode AIM_RELEASE): giữ phím càng lâu, đấm càng mạnh, nổ càng rộng, hất càng xa và cao.
## Giữ dưới charge_min giây = đấm thường; từ charge_min tới charge_max tăng đều; đầy thì thanh nảy
## charge_full_hold giây rồi tự đấm (charge_auto_release), hoặc giữ ở mức đầy nếu tắt.
## Đấm bay: đang giữ phím mà bấm đánh thường thì nắm đấm bay theo hướng chuột, dùng mức tụ lúc đó,
## nổ ở kẻ địch đầu tiên / tường / cuối tầm. Yếu hơn đấm gần theo fly_power_ratio, fly_push_ratio.

@export_group("Hỏa Quyền")
@export var windup := 0.2
@export var blast_radius: Array[float] = [1.0, 1.25]
@export_range(0.0, 1.0) var secondary_ratio := 0.6
@export var burn_status: StatusData
@export var burn_stacks: Array[int] = [2, 3]

@export_group("Tụ lực")
@export var charge_min := 0.15
@export var charge_max := 1.2
## Hệ số nhân khi tụ đầy (tăng đều từ 1).
@export var charge_power_mult := 2.2
@export var charge_knockback_mult := 2.0
@export var charge_radius_mult := 1.6
## Lực hất lên (m/s) khi tụ đầy; tụ một phần thì theo tỉ lệ.
@export var charge_knockup := 6.0
## Tốc độ đi khi đang giữ phím tụ lực (tỉ lệ tốc độ thường). 0 = đứng yên tụ lực.
@export_range(0.0, 1.0) var charge_move_speed := 0.0
## Tụ đầy thì tự đấm luôn, không chờ người chơi thả phím.
@export var charge_auto_release := true
## Đầy rồi thì thanh nảy / nhấp nháy bấy nhiêu giây trước khi tự đấm (0 = đấm ngay).
@export var charge_full_hold := 0.25

@export_group("Đấm bay")
## Tầm tính từ người đấm (m).
@export var fly_range := 9.0
## m/s
@export var fly_speed := 18.0
## Sát thương so với đấm gần cùng mức tụ.
@export_range(0.0, 1.0) var fly_power_ratio := 0.6
## Đẩy lùi và hất tung so với đấm gần.
@export_range(0.0, 1.0) var fly_push_ratio := 0.5

func get_dotted_range() -> float:
	return fly_range

## 0 = đấm thường, 1 = tụ đầy.
func get_charge_ratio(held: float) -> float:
	if charge_max <= charge_min:
		return 0.0
	return clampf((held - charge_min) / (charge_max - charge_min), 0.0, 1.0)

## Giữ đủ lâu để tự đấm: đầy rồi thêm charge_full_hold giây.
func is_charge_ready(held: float) -> bool:
	return charge_auto_release and held >= charge_max + maxf(charge_full_hold, 0.0)

func get_reach(level: int) -> float:
	return get_area_size(level).x

func get_width(level: int) -> float:
	return get_area_size(level).y

func get_blast_radius(level: int) -> float:
	return _f(blast_radius, level)

func get_burn_stacks(level: int) -> int:
	return _i(burn_stacks, level)
