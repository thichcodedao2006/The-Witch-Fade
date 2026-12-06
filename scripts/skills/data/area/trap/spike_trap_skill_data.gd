# res://scripts/skills/data/area/trap/spike_trap_skill_data.gd
class_name SpikeTrapSkillData
extends TrapSkillData

## Số liệu riêng của MOC-04 Bãi Gai (kế thừa TrapSkillData: lifetime, rearm_time, max_count).
## - power / knockback / knockup: mỗi lần bãi ĐÂM (hất tung nhẹ, đẩy lùi).
## - control_duration: thời gian Chậm mỗi lần đâm / bùng.
## - max_count: số bãi tối đa = số hạt ném được trong một chuỗi (Lv1 2, Lv2 3).

@export_group("Ném liên tiếp")
## Sau mỗi lần ném, nhấn lại trong khoảng này (giây) thì ném thêm hạt. Hết giờ: bắt đầu hồi chiêu.
@export var throw_window := 2.0

@export_group("Bùng gai (nhấn lại lúc hồi chiêu)")
@export var burst_power: Array[float] = [30.0, 35.0]
@export var burst_knockback: Array[float] = [9.0, 9.0]
## Lực hất lên khi bùng (m/s).
@export var burst_knockup: Array[float] = [9.0, 9.0]

@export_group("Vững (người chơi đứng trong bãi)")
## Tỉ lệ giảm sát thương nhận vào: 0.2 = −20%.
@export var steady_reduction: Array[float] = [0.2, 0.25]

func get_burst_power(level: int) -> float:
	return _f(burst_power, level)

func get_burst_knockback(level: int) -> float:
	return _f(burst_knockback, level)

func get_burst_knockup(level: int) -> float:
	return _f(burst_knockup, level)

func get_steady_reduction(level: int) -> float:
	return _f(steady_reduction, level)
