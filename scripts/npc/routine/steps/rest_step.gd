class_name RestStep
extends RoutineStep

## Mệt thì tới chỗ ngồi trống gần nhất trong seats để nghỉ. Hết chỗ thì bỏ bước.

## Ra xa chỗ ngồi chừng này sang bên thì chắc chắn qua khỏi đầu ghế dài (mét).
const CLEAR_SIDE := 2.7

@export var seats: Array[RoutineSpot] = []

## Vòng ra trước ghế rồi mới ngồi vào, không đi xuyên từ sau lưng ghế.
func _entry_point() -> Vector3:
	return _spot.global_position + _spot.face_dir() * 0.9

func _entry_reach() -> float:
	return 0.35

## Đang ở sau lưng ghế: bước ngang qua khỏi đầu ghế, rồi mới đi lên phía trước.
func _approach_point(n: NPCCharacter) -> Vector3:
	var face := _spot.face_dir()
	var side := face.cross(Vector3.UP)
	var from := n.global_position - _spot.global_position
	var front := from.dot(face)
	if front > 0.5:
		return _entry_point()
	var across := from.dot(side)
	if across < 0.0:
		side = -side
		across = -across
	if front > -2.0 and across < CLEAR_SIDE - 0.3:
		return _spot.global_position + side * CLEAR_SIDE + face * minf(front, -0.9)
	return _spot.global_position + side * CLEAR_SIDE + face * 0.9

func _choose_spot(n: NPCCharacter) -> RoutineSpot:
	var best: RoutineSpot = null
	for s in seats:
		if s and s.is_free_for(n) and (best == null
				or n.flat_distance(s.global_position) < n.flat_distance(best.global_position)):
			best = s
	return best
