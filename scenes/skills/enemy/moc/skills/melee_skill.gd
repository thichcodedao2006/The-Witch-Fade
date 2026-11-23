class_name EnemyMeleeSkill
extends SkillInstance

## Đòn cận chiến cơ bản của quái (cú đốt, cú cắn, cú quật…):
## sinh vùng đánh hit_scene trước mặt người dùng, theo hướng đã khóa lúc gồng.
## Bán kính vùng lấy từ SkillData.area_size (CIRCLE: x = bán kính).

## Scene vùng đánh (gốc là MeleeHit). Dựng shape trong Editor.
@export var hit_scene: PackedScene
## Tâm vùng đánh cách người dùng bao xa về phía trước (mét).
@export var reach := 0.9
## Độ cao tâm vùng đánh so với chân người dùng (mét).
@export var hit_height := 0.6

func _execute(level: int, dir: Vector3, _target: Vector3) -> void:
	var flat := Vector3(dir.x, 0.0, dir.z).normalized()
	var pos := caster.global_position + flat * reach + Vector3.UP * hit_height
	spawn_entity(hit_scene, pos, level, flat)
