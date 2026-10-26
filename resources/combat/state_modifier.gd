class_name StatModifier
extends Resource

@export var stat: Constants.Stat = Constants.Stat.SPELL_DAMAGE
@export var op: Constants.ModifierOp = Constants.ModifierOp.PERCENT_ADD
@export var value: float = 0.0
## Thời hạn (giây). Số âm nghĩa là vĩnh viễn, cho tới khi bị gỡ.
@export var duration: float = -1.0
## Các modifier cùng nhóm không cộng dồn: chỉ cái mạnh nhất có tác dụng.
## Ví dụ mọi hiệu ứng Làm chậm dùng chung nhóm "slow".
@export var stack_group: StringName = &""
	
# Gán lúc chạy, không lưu trong file
var source: StringName = &""
var time_left: float = 0.0

func is_timed() -> bool:
	return duration >= 0.0

## Độ mạnh, dùng để so sánh trong cùng nhóm.
func strength() -> float:
	if op == Constants.ModifierOp.MULTIPLY:
		return absf(value - 1.0)     # ×0.6 mạnh hơn ×0.8
	return absf(value)
