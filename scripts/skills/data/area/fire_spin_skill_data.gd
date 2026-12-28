class_name FireSpinSkillData
extends SkillData

## HOA-03 Lốc Lửa: ngắm vòng (area_shape CIRCLE, area_size x = bán kính), đặt lốc tại điểm nhắm
## trong target_range. Băng qua tường lửa: power sát thương + cross_burn_stacks Cháy.
## Trong lốc: + inside_burn_stacks Cháy mỗi inside_interval. Lốc tự tan: Bùng nổ.
## Nhấn lại khi lốc còn: kéo quái vào tâm, cột lửa giáng xuống (strike_*) rồi Bùng nổ.

@export_group("Lốc Lửa")
@export var duration: Array[float] = [3.0, 3.5]
@export var burn_status: StatusData
@export_range(0, 10) var inside_burn_stacks := 1
@export var inside_interval := 0.5
@export_range(0, 10) var cross_burn_stacks := 3
## Độ dày tường lửa (m), chia đều hai bên mép.
@export var wall_thickness := 0.5
## Mỗi mục tiêu chỉ chịu đòn băng qua 1 lần trong khoảng này (giây).
@export var cross_cooldown := 1.0
## Hệ số sát thương Bùng nổ khi lốc tan.
@export var burst_mult := 1.0

@export_group("Nhấn lại: kéo quái, cột lửa")
## Kéo quái đứng cách tường lửa tới chừng này mét về phía ngoài.
@export var pull_margin := 1.0
@export var pull_time := 0.25
## Quái dừng cách tâm bấy nhiêu mét. Quái miễn khựng (boss, mini-boss) không bị kéo.
@export var pull_min_distance := 0.55
@export var strike_power: Array[float] = [60.0, 75.0]
@export_range(0, 10) var strike_burn_stacks := 3
## Cột lửa chạm đất sau bấy nhiêu giây kể từ lúc nhấn lại.
@export var strike_time := 0.3
## Bùng nổ sau khi cột chạm đất bao lâu (giây).
@export var strike_burst_delay := 0.12

func get_strike_power(level: int) -> float:
	return _f(strike_power, level)

func get_duration(level: int) -> float:
	return _f(duration, level)

## Bán kính (m) = area_size.x, cùng số với vòng ngắm.
func get_radius(level: int) -> float:
	return get_area_size(level).x
