# res://skills/core/area_skill_data.gd
class_name AreaSkillData
extends SkillData

## Số liệu skill TẠO MỘT VÙNG tại điểm nhắm (Rễ Trói, Bãi Gai…).

@export_group("Vùng")
## Thời gian báo trước trước khi vùng gây đòn.
@export var delay: Array[float] = [0.0, 0.0]
## Thời gian khống chế theo cấp cho hiệu ứng is_control (vd. Trói 1,5 / 1,8 s). 0 = giữ nguyên.
@export var control_duration: Array[float] = [0.0, 0.0]

func get_delay(level: int) -> float:
	return _f(delay, level)

func get_control_duration(level: int) -> float:
	return _f(control_duration, level)

func apply_control_duration(statuses: Array[StatusData], level: int) -> Array[StatusData]:
	return SkillData.with_control_duration(statuses, _f(control_duration, level))
