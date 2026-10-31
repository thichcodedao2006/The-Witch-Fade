class_name AreaSkillData
extends SkillData

## Số liệu skill tạo vùng tại điểm nhắm.

@export_group("Vùng")
## Thời gian báo trước trước khi vùng gây đòn.
@export var delay: Array[float] = [0.0, 0.0]
## Thời gian khống chế theo cấp cho hiệu ứng is_control (vd. Trói 1,5 / 1,8 s).
## 0 = giữ thời gian gốc của StatusData.
@export var control_duration: Array[float] = [0.0, 0.0]

func get_delay(level: int) -> float:
	return _f(delay, level)

## Áp thời gian khống chế theo cấp lên danh sách hiệu ứng của thực thể.
func apply_control_duration(statuses: Array[StatusData], level: int) -> Array[StatusData]:
	var duration := _f(control_duration, level)
	var out: Array[StatusData] = []
	for s in statuses:
		if s == null:
			continue
		if s.is_control and duration > 0.0:
			var c: StatusData = s.duplicate()
			c.duration = duration
			out.append(c)
		else:
			out.append(s)
	return out
