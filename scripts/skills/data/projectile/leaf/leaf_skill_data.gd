class_name LeafSkillData
extends ProjectileSkillData

## MOC-00 Lá Phi Đao: combo 4 nhịp (quạt, quạt, vòng cung, lốc lá).
## Số liệu từng nhịp nằm trong steps. Sau nhịp cuối combo về nhịp 1.
## range_m (của ProjectileSkillData) = tầm bay của lá ở nhịp quạt.

@export_group("Combo")
@export var steps: Array[LeafComboStep] = []
## Khoảng nghỉ tối đa giữa hai lần bấm để giữ combo (giây).
@export var combo_window := 1.0
## Hiệu ứng Độc, mỗi stack = áp một lần.
@export var poison_status: StatusData
## Choáng của lốc lá (áp lần đầu lốc trúng mỗi địch).
@export var stun_status: StatusData
