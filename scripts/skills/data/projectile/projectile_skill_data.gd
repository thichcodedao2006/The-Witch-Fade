class_name ProjectileSkillData
extends SkillData

## Số liệu skill bắn một quạt đạn.

@export_group("Đạn")
@export var projectile_count: Array[int] = [1, 1]
@export var spread_degrees := 0.0
@export var range_m: Array[float] = [7.0, 7.0]

@export_group("Hiệu ứng đặc biệt mỗi loạt")
## Xác suất mỗi loạt có MỘT viên ngẫu nhiên mang hiệu ứng đặc biệt của đạn (bonus_status).
@export_range(0.0, 1.0) var bonus_chance := 0.0

func get_projectile_count(level: int) -> int:
	return _i(projectile_count, level, 1)

func get_range(level: int) -> float:
	return _f(range_m, level)
