# res://skills/core/line_skill.gd
class_name LineSkill
extends SkillInstance

## Sinh một thực thể dạng đường tại điểm thi triển, hướng theo hướng nhắm.

## Scene thực thể theo cấp [Lv1, Lv2]. Một phần tử: dùng cho mọi cấp.
@export var line_scenes: Array[PackedScene] = []

func _execute(level: int, dir: Vector3, _target: Vector3) -> void:
	spawn_entity(SkillData.pick(line_scenes, level), get_cast_origin(dir), level, dir)
