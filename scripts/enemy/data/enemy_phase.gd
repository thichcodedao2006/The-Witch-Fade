class_name EnemyPhase
extends Resource
## thường dùng cho mini boss và boss. Khi máu đến một mức thì chuyển trạng thái


## Vào phase này khi máu xuống dưới tỉ lệ này (0.5 = 50%).
@export_range(0.0, 1.0) var below_health_ratio := 0.5
@export var move_speed_multiplier := 1.0
## Nhân mọi sát thương gây ra trong phase này.
@export var damage_multiplier := 1.0
