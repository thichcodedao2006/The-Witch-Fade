class_name FlameChargeSkillData
extends SkillData

## HOA-02 Hỏa Tốc: lướt theo phím di chuyển (như lướt thường), bất tử khi lướt, đi xuyên quái.
## Quái bị lướt qua nhận power + Cháy (mỗi con 1 lần). Đường lướt để lại vệt lửa gây đòn theo nhịp.
## Lướt xong: đòn kế tiếp (skill hay đòn nền) mạnh hơn empower_ratio, buff chờ tối đa empower_wait giây.
## area_shape LINE: area_size x = quãng lướt (m), y = bề rộng vùng trúng / vệt lửa (m).

@export_group("Lướt")
## m/s. 25 → 5 m mất 0,2 s (bằng lướt thường).
@export var dash_speed := 25.0
@export var burn_status: StatusData
@export var burn_stacks: Array[int] = [2, 2]

@export_group("Vệt lửa")
@export var trail_duration: Array[float] = [3.0, 3.0]
@export var trail_dps: Array[float] = [10.0, 10.0]
## Giây giữa hai nhịp gây đòn của vệt lửa.
@export var trail_tick := 0.5

@export_group("Tăng lực đòn kế tiếp")
@export var empower_ratio: Array[float] = [0.15, 0.2]
@export var empower_wait := 5.0

func get_distance(level: int) -> float:
	return get_area_size(level).x

func get_width(level: int) -> float:
	return get_area_size(level).y

func get_burn_stacks(level: int) -> int:
	return _i(burn_stacks, level)

func get_trail_duration(level: int) -> float:
	return _f(trail_duration, level)

func get_trail_dps(level: int) -> float:
	return _f(trail_dps, level)

func get_empower_ratio(level: int) -> float:
	return _f(empower_ratio, level)
