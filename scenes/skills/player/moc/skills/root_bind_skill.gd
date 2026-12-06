# res://scenes/skills/player/moc/skills/root_bind_skill.gd
class_name RootBindSkill
extends AreaSkill

## MOC-02 Rễ Trói. Người chơi khụy gối (anim root_kneel, 13 khung · 16 fps), tay phải đập đất ở khung 4
## → vòng xanh nở dưới chân (cast_ring_scene). Điềm báo (telegraph_scene) hiện ngay tại điểm nhắm,
## hết delay của AreaSkillData thì vùng rễ (zone_scenes) mọc lên.

## Vòng xanh dưới chân người chơi lúc tay chạm đất (tùy chọn).
@export var cast_ring_scene: PackedScene
## Lúc tay chạm đất: khung 4 của root_kneel ở 16 fps = 0,25 s.
@export var cast_ring_delay := 0.25
## Nâng vòng khỏi mặt đất một chút để không chìm vào sàn.
@export var cast_ring_height := 0.03
# Chỗ đặt vòng theo chân sprite: follow_sprite_feet / sprite_feet_row nằm ở SkillInstance.

func _execute(level: int, dir: Vector3, target: Vector3) -> void:
	_spawn_cast_ring()
	super._execute(level, dir, target)

func _spawn_cast_ring() -> void:
	if cast_ring_scene == null:
		return
	await get_tree().create_timer(cast_ring_delay, false).timeout
	if not is_inside_tree() or not is_instance_valid(caster):
		return
	var feet := caster.global_position + _visual_feet_offset()
	feet = Ground.snap(caster, feet, Ground.WORLD_MASK, 0.5, 3.0)
	spawn_effect(cast_ring_scene, feet + Vector3.UP * cast_ring_height)
