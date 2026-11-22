class_name EmberSkillData
extends ProjectileSkillData

## HOA-00 Tàn Lửa: thêm số liệu combo. Bắn liên tục: nhịp 1 → 2 → 3 → 1…
## Nhịp cuối của vòng là phát cường hóa.

@export_group("Combo")
## Số nhịp mỗi vòng. Nhịp cuối là phát cường hóa.
@export_range(2, 5) var combo_steps := 3
## Khoảng nghỉ tối đa (giây) giữa hai phát để giữ combo. Phải lớn hơn cooldown (0,7 s).
@export var combo_window := 1.2
## Phát cường hóa: hệ số Power.
@export var empowered_power_mult := 1.5
## Phát cường hóa: hệ số kích thước (hình + vùng va chạm).
@export var empowered_scale := 1.6
