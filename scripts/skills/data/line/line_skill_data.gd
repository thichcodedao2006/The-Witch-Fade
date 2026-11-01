# res://skills/core/line_skill_data.gd
class_name LineSkillData
extends SkillData

## Số liệu skill TÁC ĐỘNG DỌC MỘT ĐƯỜNG THẲNG từ người dùng theo hướng nhắm
## (Roi Dây Leo, Rừng Gai Trỗi Dậy…). Dài × rộng lấy từ area_size (area_shape = LINE).

@export_group("Đường")
@export var delay: Array[float] = [0.0, 0.0]
## Thời gian khống chế theo cấp cho hiệu ứng is_control. 0 = giữ nguyên.
@export var control_duration: Array[float] = [0.0, 0.0]

@export_group("Nhiều đường")
## Số đường mỗi lần thi triển theo cấp (vd. Roi Dây Leo: 3 sợi tỏa như cây trượng).
@export var line_count: Array[int] = [1, 1]
## Góc giữa hai đường kề nhau (độ).
@export var spread_degrees := 20.0

@export_group("Giật địch")
## Khoảng giật mục tiêu trúng về phía người dùng, theo cấp. 0 = không giật.
@export var pull_distance: Array[float] = [0.0, 0.0]
@export var pull_min_distance := 1.2

func get_delay(level: int) -> float:
	return _f(delay, level)

func apply_control_duration(statuses: Array[StatusData], level: int) -> Array[StatusData]:
	return SkillData.with_control_duration(statuses, _f(control_duration, level))

func get_pull_distance(level: int) -> float:
	return _f(pull_distance, level)

func get_line_count(level: int) -> int:
	return _i(line_count, level, 1)
