# res://scripts/utils/ground.gd
class_name Ground
extends RefCounted

## Tìm mặt đất thật (sàn, bậc, tầng dưới) bằng tia vật lý.
## Dùng cho điểm nhắm của skill chọn vùng và những thứ "rơi xuống đất" (vũng lửa, bẫy…).

## Lớp "world" trong Project Settings (layer 1).
const WORLD_MASK := 1
## Ngưỡng normal.y tối thiểu để coi bề mặt chạm là mặt đất / sàn (bỏ qua tường dựng đứng).
const DEFAULT_MIN_FLOOR_NORMAL_Y := 0.5
## Số bước dò tối đa khi xuyên qua tường chắn giữa camera và sàn.
const DEFAULT_MAX_FLOOR_STEPS := 16
const _RAY_STEP_EPS := 0.05

## Điểm chạm đầu tiên của tia from → to. Không chạm: null.
static func ray(space_from: Node3D, from: Vector3, to: Vector3, mask := WORLD_MASK) -> Variant:
	if space_from == null or not space_from.is_inside_tree():
		return null
	var q := PhysicsRayQueryParameters3D.create(from, to, mask)
	var hit := space_from.get_world_3d().direct_space_state.intersect_ray(q)
	return hit.position if not hit.is_empty() else null

## Điểm chạm mặt sàn/đất đầu tiên (normal.y >= min_normal_y) dọc tia from → to.
## Tự động xuyên qua tường dựng đứng / vách hang chắn trước camera bằng cách đẩy gốc tia
## qua điểm va chạm (không loại bỏ RID vì sàn và tường có thể dùng chung một StaticBody3D).
static func ray_floor(space_from: Node3D, from: Vector3, to: Vector3, mask := WORLD_MASK,
		min_normal_y := DEFAULT_MIN_FLOOR_NORMAL_Y, max_steps := DEFAULT_MAX_FLOOR_STEPS) -> Variant:
	if space_from == null or not space_from.is_inside_tree():
		return null
	var delta := to - from
	var remaining := delta.length()
	if remaining <= _RAY_STEP_EPS:
		return null
	var dir := delta / remaining
	var space := space_from.get_world_3d().direct_space_state
	var cur_from := from
	for _i in max_steps:
		if remaining <= _RAY_STEP_EPS:
			break
		var q := PhysicsRayQueryParameters3D.create(cur_from, to, mask)
		q.hit_back_faces = false
		q.hit_from_inside = false
		var hit := space.intersect_ray(q)
		if hit.is_empty():
			return null
		var normal: Vector3 = hit.normal
		var pos: Vector3 = hit.position
		if normal.y >= min_normal_y:
			return pos
		var step := cur_from.distance_to(pos) + _RAY_STEP_EPS
		cur_from = pos + dir * _RAY_STEP_EPS
		remaining -= step
	return null

## Thả pos thẳng xuống mặt đất bên dưới. Bắt đầu dò từ cao hơn pos `up` mét để bám được cả
## bậc / sàn cao hơn một chút. Không tìm thấy đất (vực, ngoài bản đồ): trả nguyên pos.
static func snap(space_from: Node3D, pos: Vector3, mask := WORLD_MASK,
		up := 2.5, down := 40.0) -> Vector3:
	var hit: Variant = ray_floor(space_from, pos + Vector3.UP * up, pos + Vector3.DOWN * down, mask)
	return hit if hit != null else pos
