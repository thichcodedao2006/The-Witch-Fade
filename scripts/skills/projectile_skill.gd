# res://skills/core/projectile_skill.gd
class_name ProjectileSkill
extends SkillInstance

## Bắn một quạt đạn. Số liệu đọc từ ProjectileSkillData, scene đạn chọn trong Inspector.
## Lớp con ghi đè _configure_projectile() để chỉnh từng viên.

## Scene đạn theo cấp [Lv1, Lv2]. Một phần tử: dùng cho mọi cấp.
@export var projectile_scenes: Array[PackedScene] = []
## Hiệu ứng tại tay khi bắn (tùy chọn).
@export var cast_effect: PackedScene

func _execute(level: int, dir: Vector3, _target: Vector3) -> void:
	var d := data as ProjectileSkillData
	var scene: PackedScene = SkillData.pick(projectile_scenes, level)
	if d == null or scene == null:
		push_warning("%s: cần ProjectileSkillData và scene đạn" % skill_id)
		return

	var origin := get_cast_origin(dir)
	spawn_effect(cast_effect, origin)

	var count := d.get_projectile_count(level)
	var bonus_index := randi() % count if randf() < d.bonus_chance else -1
	for i in count:
		var angle := deg_to_rad(d.spread_degrees * (i - (count - 1) * 0.5))
		var p: Projectile3D = scene.instantiate()
		p.collision_mask |= caster.target_hurt_mask
		p.source = caster
		p.skill_id = data.id
		p.power = data.get_power(level)
		p.element = data.element
		p.can_trigger_reaction = not data.is_basic()
		p.knockback_force = data.get_knockback(level)
		p.direction = dir.rotated(Vector3.UP, angle)
		p.max_distance = d.get_range(level)
		if i == bonus_index:
			p.enable_bonus_status()
		_configure_projectile(p, i, level)
		add_to_world(p, origin)

## Hook: chỉnh từng viên sau khi gán dữ liệu chung.
func _configure_projectile(_p: Projectile3D, _index: int, _level: int) -> void:
	pass
