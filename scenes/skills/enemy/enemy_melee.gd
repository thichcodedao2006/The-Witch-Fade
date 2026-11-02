## res://skills/enemy/enemy_melee.gd
#extends SkillInstance
#
### Đòn cận chiến cơ bản: vùng tròn trước mặt, gây đòn một lần rồi biến mất.
#
#func _cast() -> void:
	#var radius := area_size().x
	#global_position = caster.global_position + aim_dir * radius
#
	#var shape := SphereShape3D.new()
	#shape.radius = radius
	#var area := make_hit_area(shape, data.get_power(level))
	#area.knockback_force = data.get_knockback(level)
	#add_child(area)
#
	#await wait_physics()
	#if not is_inside_tree() or not is_instance_valid(caster):
		#queue_free()
		#return
	#area.hit_once()
	#queue_free()
