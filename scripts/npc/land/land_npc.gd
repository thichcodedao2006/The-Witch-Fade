# res://npc/core/land_npc.gd
class_name LandNPC
extends NPCCharacter

## NPC đi trên đất: có trọng lực, dừng lại trước tường và mép vực (RayCast tùy chọn).
##
##   Direction
##   ├── FrontRayCast3D   đụng tường chưa? (tùy chọn)
##   └── DownRayCast3D    phía trước còn đất không? (tùy chọn)

var front_ray_cast: RayCast3D
var down_ray_cast: RayCast3D

func _ready() -> void:
	gravity_enabled = true
	front_ray_cast = get_node_or_null("Direction/FrontRayCast3D")
	down_ray_cast = get_node_or_null("Direction/DownRayCast3D")
	super._ready()

func is_path_blocked() -> bool:
	if is_on_wall():
		return true
	if front_ray_cast and front_ray_cast.is_colliding():
		return true
	return down_ray_cast != null and not down_ray_cast.is_colliding()

func move_to_point(point: Vector3, speed: float, arrive_distance := 0.3) -> bool:
	var arrived := super.move_to_point(point, speed, arrive_distance)
	if not arrived and is_path_blocked():
		stop_moving()
	return arrived
