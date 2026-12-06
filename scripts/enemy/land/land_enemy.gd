# res://enemies/core/land_enemy.gd
class_name LandEnemy
extends EnemyCharacter

## Quái đi trên đất: có trọng lực, dừng lại trước tường và mép vực.
##
##   Direction
##   ├── FrontRayCast3D   đụng tường chưa? (target ~ (0, 0, 0.8), mask = world)
##   └── DownRayCast3D    phía trước còn đất không? (đặt lệch +Z, target ~ (0, -1.2, 0))

var front_ray_cast: RayCast3D
var down_ray_cast: RayCast3D

func _ready() -> void:
	gravity_enabled = true
	set_collision_mask_value(Constants.Layers.SKILL_WALL, true)   # bị khối cản của skill chặn (Rễ Trói)
	front_ray_cast = get_node_or_null("Direction/FrontRayCast3D")
	down_ray_cast = get_node_or_null("Direction/DownRayCast3D")
	super._ready()

func is_touch_wall() -> bool:
	return front_ray_cast != null and front_ray_cast.is_colliding()

func is_can_fall() -> bool:
	return down_ray_cast != null and not down_ray_cast.is_colliding()

func is_path_blocked() -> bool:
	return is_touch_wall() or is_can_fall()

## Đi bộ về phía point; phía trước là tường hoặc vực thì dừng lại.
func move_to_point(point: Vector3, arrive_distance := 0.3) -> bool:
	var arrived := super.move_to_point(point, arrive_distance)
	if not arrived and is_path_blocked():
		stop_moving()
	return arrived
