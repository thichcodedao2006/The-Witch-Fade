# res://scripts/utils/ground.gd
class_name Ground
extends RefCounted

## Tìm mặt đất thật (sàn, bậc, tầng dưới) bằng tia vật lý.
## Dùng cho điểm nhắm của skill chọn vùng và những thứ "rơi xuống đất" (vũng lửa, bẫy…).

## Lớp "world" trong Project Settings (layer 1).
const WORLD_MASK := 1

## Điểm chạm đầu tiên của tia from → to. Không chạm: null.
static func ray(space_from: Node3D, from: Vector3, to: Vector3, mask := WORLD_MASK) -> Variant:
	if space_from == null or not space_from.is_inside_tree():
		return null
	var q := PhysicsRayQueryParameters3D.create(from, to, mask)
	var hit := space_from.get_world_3d().direct_space_state.intersect_ray(q)
	return hit.position if not hit.is_empty() else null

## Thả pos thẳng xuống mặt đất bên dưới. Bắt đầu dò từ cao hơn pos `up` mét để bám được cả
## bậc / sàn cao hơn một chút. Không tìm thấy đất (vực, ngoài bản đồ): trả nguyên pos.
static func snap(space_from: Node3D, pos: Vector3, mask := WORLD_MASK,
		up := 2.5, down := 40.0) -> Vector3:
	var hit: Variant = ray(space_from, pos + Vector3.UP * up, pos + Vector3.DOWN * down, mask)
	return hit if hit != null else pos
