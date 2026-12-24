class_name GrappleSkillData
extends SkillData

## Số liệu skill ĐU DÂY (MOC-01): phóng dây thẳng theo hướng nhắm, bám vật thể thì kéo người dùng tới.
## area_shape LINE: area_size x = tầm dây (m), y = bề rộng dây (m). power = sát thương khi dây chạm quái.

@export_group("Đu")
## m/s. Dây 9 m bay khoảng 7,5 m, ở 34 m/s mất khoảng 0,22 s.
@export var fly_speed := 34.0
## Bám trong tầm nhưng quá gần thì vẫn bay ít nhất chừng này giây (0 = không ép).
@export var min_fly_time := 0.1
## Dừng cách bề mặt vật bám bấy nhiêu mét (vừa một sải chân đá).
@export var stop_distance := 1.35

@export_group("Dây chạm quái")
## Hiệu ứng áp lên quái bị dây quét qua (Choáng, Quấn quanh…).
@export var vine_statuses: Array[StatusData] = []

@export_group("Cú đá cuối đường")
@export var kick_power: Array[float] = [25.0, 35.0]
## Bán kính nổ lá (m) quanh chỗ đá.
@export var kick_radius: Array[float] = [2.0, 2.5]
@export var kick_statuses: Array[StatusData] = []


func get_kick_power(level: int) -> float:
	return _f(kick_power, level)

func get_kick_radius(level: int) -> float:
	return _f(kick_radius, level)
