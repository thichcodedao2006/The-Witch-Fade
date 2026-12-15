class_name FlamethrowerSkillData
extends SkillData

## HOA-01 Phóng Hỏa: ngắm nón (area_shape CONE, area_size x = tầm m, y = góc độ),
## thả phím → phun lửa duration giây theo hướng cố định, vừa đi vừa phun (chậm).
## Sát thương mỗi nhịp = power (theo cấp). Khoảng cách nhịp = duration / tick_count.

@export_group("Phóng Hỏa")
@export var duration := 5.0
@export var tick_count: Array[int] = [10, 12]
@export var burn_status: StatusData
@export_range(0, 10) var burn_per_tick := 1
## Hệ số tốc độ di chuyển khi đang phun (0.5 = chậm 50%).
@export_range(0.1, 1.0) var move_speed_mult := 0.5
## Tốc độ xoay luồng lửa theo con trỏ khi đang phun (độ/giây). 0 = khóa hướng như cũ.
@export var turn_speed_deg := 90.0
## Thân nhân vật chỉ đổi hướng khi luồng lửa lệch quá ranh giới ô 45° thêm chừng này độ
## (tránh nhấp nháy giữa hai hướng sprite).
@export_range(0.0, 20.0) var facing_hysteresis_deg := 8.0

func get_tick_count(level: int) -> int:
	return _i(tick_count, level, 1)

## Tầm nón (m) = area_size.x, cùng số với vòng ngắm.
func get_cone_range(level: int) -> float:
	return get_area_size(level).x

## Góc nón (độ) = area_size.y, cùng số với vòng ngắm.
func get_cone_angle(level: int) -> float:
	return get_area_size(level).y
