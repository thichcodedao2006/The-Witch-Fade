# res://skills/core/area_skill.gd
class_name AreaSkill
extends SkillInstance

## Skill tạo vùng tại điểm nhắm.
## 1. Sinh vòng báo trước (telegraph_scene) ngay khi bấm.
## 2. Chờ delay (AreaSkillData) rồi sinh thực thể gây đòn (zone_scenes) tại cùng điểm.
## Kích thước theo cấp do từng thực thể tự xử lý (SkillEntity.scale_with_level).

## Vòng báo trước (tùy chọn).
@export var telegraph_scene: PackedScene
## Thực thể gây đòn theo cấp [Lv1, Lv2]. Một phần tử: dùng cho mọi cấp.
@export var zone_scenes: Array[PackedScene] = []

func _execute(level: int, dir: Vector3, target: Vector3) -> void:
	var d := data as AreaSkillData
	if telegraph_scene:
		spawn_entity(telegraph_scene, target, level, dir)

	var delay: float = d.get_delay(level) if d else 0.0
	if delay > 0.0:
		await get_tree().create_timer(delay, false).timeout
		if not is_inside_tree() or not is_instance_valid(caster):
			return

	spawn_entity(SkillData.pick(zone_scenes, level), target, level, dir)
