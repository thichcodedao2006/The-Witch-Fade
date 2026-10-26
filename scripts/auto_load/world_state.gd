extends Node
## Kiểm soát các trạng thái của các đồ vật trong thế giới.
## VD: rương, nhà, cây cối, ...
var _flags: Dictionary = {}

func set_flag(flag: String, value: Variant = true) -> void:
	if _flags.get(flag) == value:
		return
	_flags[flag] = value
	EventBus.flag_changed.emit(flag, value)

func get_flag(flag: String, default: Variant = null) -> Variant:
	return _flags.get(flag, default)

func is_set(flag: String) -> bool:
	return bool(_flags.get(flag, false))

## Dùng cho các bộ đếm, ví dụ số bụi cây bị đốt gần làng.
func add_counter(flag: String, amount: int = 1) -> int:
	var value: int = int(_flags.get(flag, 0)) + amount
	set_flag(flag, value)
	return value

func reset() -> void:
	_flags.clear()

func to_dict() -> Dictionary:
	return _flags.duplicate(true)

func from_dict(data: Dictionary) -> void:
	_flags = data.duplicate(true)
