class_name WalkPath
extends RefCounted

## Đường đi tự động trong cutscene đổi khu. Điểm đầu là marker được gán (WalkTarget), các Marker3D con trực tiếp của
## nó là những chặng tiếp theo, từ trên xuống. Muốn đi thẳng thì để một marker không có con.

## Đường nhiều chặng luôn được đủ giờ để đi hết với tốc độ này (m/s), dù max_duration ngắn hơn: dừng giữa chừng có
## thể kẹt giữa vùng chuyển cảnh và tường.
const SLOWEST_PACE := 2.5


static func points(marker: Node3D) -> PackedVector3Array:
	var out := PackedVector3Array()
	if marker == null:
		return out
	out.append(marker.global_position)
	for child in marker.get_children():
		if child is Marker3D:
			out.append((child as Marker3D).global_position)
	return out


static func length_from(start: Vector3, path: PackedVector3Array) -> float:
	var out := 0.0
	for p in path:
		out += Vector2(p.x - start.x, p.z - start.z).length()
		start = p
	return out


## Cho walker (PlayerCharacter) đi hết đường, tối đa max_duration giây cho cả đường (xem SLOWEST_PACE).
static func walk(walker: Node3D, marker: Node3D, speed_scale: float, max_duration: float, stop_dist: float = 0.35) -> void:
	var path := points(marker)
	var start := Engine.get_physics_frames()
	if path.size() > 1:
		max_duration = maxf(max_duration, length_from(walker.global_position, path) / SLOWEST_PACE)
	for i in path.size():
		var left := max_duration - float(Engine.get_physics_frames() - start) / Engine.physics_ticks_per_second
		if left <= 0.0 or not is_instance_valid(walker) or not walker.is_inside_tree():
			break
		await walker.walk_to_point(path[i], speed_scale, left, stop_dist, i == path.size() - 1)
	if is_instance_valid(walker) and walker.has_method("clear_scripted_move"):
		walker.clear_scripted_move()
