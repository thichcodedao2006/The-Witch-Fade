class_name EnemyAttack
extends Resource

## Một đòn của quái. Quái có thể có nhiều đòn, chọn theo khoảng cách, phase, trọng số.

@export var skill: SkillData
## Animation của đòn này (tên gốc, không kèm hướng), vd "sting".
## Để trống: dùng anim_attack của quái.
@export var anim := ""
@export var min_range := 0.0          # người chơi gần hơn mức này thì không dùng
@export var max_range := 2.0          # xa hơn thì không với tới
@export var weight := 1.0             # nhiều đòn đủ điều kiện thì chọn ngẫu nhiên theo trọng số
@export var windup := 0.5             # gồng trước khi ra đòn, để người chơi kịp né
@export var recover := 0.6            # đứng yên sau đòn
@export var min_phase := 0            # chỉ dùng từ phase này trở đi
## Chỉ ra đòn khi đường tới mục tiêu trống (không có cây / đá / tường). Bật cho đòn lao húc.
@export var needs_clear_path := false
@export var max_phase := -1           # chỉ dùng tới phase này (-1 = không giới hạn)

func allowed_in_phase(p: int) -> bool:
	return p >= min_phase and (max_phase < 0 or p <= max_phase)
