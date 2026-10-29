class_name SkillData
extends Resource


enum AreaShape { NONE, CIRCLE, LINE }

@export var id: StringName = &""             # vd. &"MOC-02"
@export var display_name := ""
@export var element: Constants.Element = Constants.Element.NONE
@export var category: Constants.SkillCategory = Constants.SkillCategory.ATTACK
@export_multiline var description := ""
## Icon trên thanh skill (HUD).
@export var icon: Texture2D

@export_group("Cấp")
## Cấp thấp nhất có thể sở hữu. Tối thượng = 2 (chỉ có Lv2).
@export_range(1, 2) var min_level := 1
## Đòn nền = 1 (không có Lv2, tăng qua ô Sức mạnh).
@export_range(1, 2) var max_level := 2

@export_group("Vùng tác động")
## Hình vùng hiện khi giữ phím nhắm, và cũng là vùng gây sát thương của skill.
@export var area_shape: AreaShape = AreaShape.NONE
## Theo cấp [Lv1, Lv2]. CIRCLE: x = bán kính. LINE: x = chiều dài, y = chiều rộng (mét).
@export var area_size: Array[Vector2] = [Vector2.ZERO, Vector2.ZERO]

@export_group("Chi phí theo cấp [Lv1, Lv2]")
@export var power: Array[float] = [0.0, 0.0]
@export var mana_cost: Array[float] = [0.0, 0.0]
@export var cooldown: Array[float] = [0.0, 0.0]
@export var knockback: Array[float] = [0.0, 0.0]    # lực đẩy lùi (m/s), 0 = không đẩy

@export_group("Thi triển")
## Khóa di chuyển của người dùng trong lúc thi triển (giây).
@export var cast_lock := 0.0
## Skill đặt vùng (CIRCLE): tâm vùng đặt tại con trỏ, kẹp trong tầm này. 0 = vùng tại người dùng.
@export var target_range := 0.0
## Scene chứa SkillInstance, được tạo mỗi lần thi triển.
@export var cast_point: StringName = &"CastPoint"
@export var scene: PackedScene

func clamp_level(level: int) -> int:
	return clampi(level, min_level, max_level)

func get_mana_cost(level: int) -> float:
	return _pick(mana_cost, level)

func get_cooldown(level: int) -> float:
	return _pick(cooldown, level)

func get_power(level: int) -> float:
	return _pick(power, level)

func get_knockback(level: int) -> float:
	return _pick(knockback, level)

func get_area_size(level: int) -> Vector2:
	if area_size.is_empty():
		return Vector2.ZERO
	return area_size[clampi(level - 1, 0, area_size.size() - 1)]

func _pick(values: Array[float], level: int) -> float:
	if values.is_empty():
		return 0.0
	return values[clampi(level - 1, 0, values.size() - 1)]

func is_ultimate() -> bool:
	return category == Constants.SkillCategory.ULTIMATE
