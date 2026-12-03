class_name EmberSkillData
extends ProjectileSkillData

## HOA-00 Tàn Lửa: combo theo nhịp + Xung Lửa sau khi lướt.
## Số liệu từng nhịp nằm trong steps. Nhịp cuối là heavy, sau nhịp cuối combo về nhịp 1.

@export_group("Combo")
@export var steps: Array[EmberComboStep] = []
## Khoảng nghỉ tối đa giữa hai đòn để giữ combo (giây).
@export var combo_window := 0.9
## Tỉ lệ sát thương lên các địch quanh vụ nổ.
@export_range(0.0, 1.0) var secondary_ratio := 0.6
## Hiệu ứng Cháy, mỗi stack = áp một lần.
@export var burn_status: StatusData

@export_group("Xung Lửa (đánh ngay sau lướt)")
@export var dash_strike_enabled := true
## Đánh trong khoảng này (giây) sau khi lướt xong thì ra Xung Lửa.
@export var dash_strike_window := 0.25
@export var dash_strike_lunge := 1.0
## Tâm vụ nổ cách người chơi (m) theo hướng ngắm.
@export var dash_strike_offset := 0.8
@export var dash_strike_radius := 1.5
@export var dash_strike_power: Array[float] = [40.0, 40.0]
@export_range(0, 30) var dash_strike_burn := 2

func get_dash_strike_power(level: int) -> float:
	return _f(dash_strike_power, level)
