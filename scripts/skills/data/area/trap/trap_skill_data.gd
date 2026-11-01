# res://skills/core/trap_skill_data.gd
class_name TrapSkillData
extends AreaSkillData

## Số liệu skill đặt BẪY tồn tại lâu tại điểm nhắm (Bãi Gai…).
## Kế thừa AreaSkillData: delay, control_duration, apply_control_duration().
## Bán kính bãi lấy từ area_size (area_shape = CIRCLE).

@export_group("Bẫy")
## Thời gian bãi tồn tại theo cấp (giây).
@export var lifetime: Array[float] = [10.0, 10.0]
## Thời gian hồi giữa hai lần đâm (giây).
@export var rearm_time := 1.0
## Số bãi tối đa cùng lúc theo cấp. Đặt thêm thì bãi cũ nhất tàn đi.
@export var max_count: Array[int] = [2, 3]

func get_lifetime(level: int) -> float:
	return _f(lifetime, level)

func get_max_count(level: int) -> int:
	return _i(max_count, level, 1)
