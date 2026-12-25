class_name RoutineSpot
extends Marker3D

## Một chỗ làm việc / chỗ ngồi trong làng. Mỗi lúc chỉ một NPC được giữ chỗ.
## Xoay node để chọn hướng mặt: NPC nhìn theo trục +Z (mũi tên xanh dương) của node này.
## Đặt chỗ đứng cách nhà, giếng, thùng ít nhất 0,5 m để NPC không bị đẩy ra.

var _occupant: NPCCharacter = null
var _arrived := false

func is_free_for(n: NPCCharacter) -> bool:
	return not is_instance_valid(_occupant) or _occupant == n

func reserve(n: NPCCharacter) -> void:
	_occupant = n
	_arrived = false

func mark_arrived() -> void:
	_arrived = true

func release(n: NPCCharacter) -> void:
	if _occupant == n:
		_occupant = null
		_arrived = false

## Đã có người đứng / ngồi đúng chỗ này chưa (đang trên đường tới thì chưa tính).
func has_someone() -> bool:
	return is_instance_valid(_occupant) and _arrived

func face_dir() -> Vector3:
	return global_basis.z
