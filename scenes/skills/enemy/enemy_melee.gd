# res://skills/enemy/enemy_melee.gd
extends SkillInstance

## Đòn cận chiến cơ bản của quái: vùng cầu trước mặt, gây đòn một lần rồi biến mất.
## Bán kính = area_size.x của SkillData (theo cấp).
## Scene dùng chung cho nhiều loài: để trống skill_id, SkillCaster gán id khi tạo từ SkillData.
## Instance được SkillCaster giữ lại để dùng lại → KHÔNG queue_free() chính nó, chỉ xóa vùng đánh.

func _execute(level: int, dir: Vector3, _target: Vector3) -> void:
	var radius := data.get_area_size(level).x
	if radius <= 0.0:
		radius = 1.0
	var flat := Vector3(dir.x, 0.0, dir.z)
	flat = flat.normalized() if flat.length() > 0.01 else caster.forward()

	var area := HitArea3D.new()
	area.auto_hit_on_enter = false
	area.collision_layer = 0
	area.collision_mask = caster.target_hurt_mask
	area.power = data.get_power(level)
	area.element = data.element
	area.can_trigger_reaction = not data.is_basic()
	area.knockback_force = data.get_knockback(level)
	area.knockup_force = data.get_knockup(level)
	area.knockback_origin = caster.global_position
	area.source = caster
	area.skill_id = data.id

	var cs := CollisionShape3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = radius
	cs.shape = sphere
	area.add_child(cs)
	add_to_world(area, caster.global_position + flat * radius)

	# Area3D cần vài physics frame mới cập nhật danh sách vùng chồng lấn
	for i in 2:
		await get_tree().physics_frame
	if is_instance_valid(area):
		if area.is_inside_tree():
			var names := area.get_overlapping_areas().map(func(a): return "%s(%s, layer %d)" % [a.name, a.owner.name if a.owner else "?", a.collision_layer])
			print("[DBG-MELEE] vùng tại %s r=%.2f mask=%d chạm: %s" % [area.global_position, radius, area.collision_mask, names])  # DEBUG tạm
			print("[DBG-MELEE] trúng %d" % area.hit_once())  # DEBUG tạm
		area.queue_free()
