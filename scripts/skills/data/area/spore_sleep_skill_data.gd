# res://scripts/skills/data/area/spore_sleep_skill_data.gd
class_name SporeSleepSkillData
extends AreaSkillData

## MOC-07 Bào Tử Ru Ngủ. Bán kính vùng = area_size.x (2,5 / 3 m). Thời gian Ngủ trên quái thường =
## control_duration (3 s); boss / mini-boss rút ngắn theo boss_duration_mult / miniboss_duration_mult
## trong sleep.tres.

@export_group("Bào tử")
## Thời gian giữ tư thế (vùng còn ru ngủ), tính từ lúc hai tay áp vào nhau [Lv1, Lv2].
@export var stance_time: Array[float] = [1.0, 1.2]
## Hiệu ứng Ngủ (resources/combat/status/sleep.tres).
@export var sleep_status: StatusData
## Chiều cao vùng (m): sương bốc cao, quái bay cũng dính.
@export var field_height := 2.6

func get_stance_time(level: int) -> float:
	return _f(stance_time, level)

## Bản Ngủ theo cấp (đã gán control_duration).
func get_sleep_status(level: int) -> StatusData:
	if sleep_status == null:
		return null
	var list: Array[StatusData] = [sleep_status]
	return apply_control_duration(list, level)[0]
