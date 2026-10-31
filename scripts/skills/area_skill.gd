# res://skills/core/area_skill.gd
class_name AreaSkill
extends SkillInstance

## Đặt một vùng tại điểm nhắm. Scene vùng (gốc là SkillEntity) tự lo báo trước, gây đòn, tàn đi.

## Scene vùng theo cấp [Lv1, Lv2]. Một phần tử: dùng cho mọi cấp.
@export var zone_scenes: Array[PackedScene] = []

func _execute(level: int, dir: Vector3, target: Vector3) -> void:
	spawn_entity(SkillData.pick(zone_scenes, level), target, level, dir)
