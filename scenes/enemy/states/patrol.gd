# res://enemies/core/states/patrol.gd
extends EnemyState

## Đi tới điểm tuần tiếp theo (patrol_points), hoặc một điểm ngẫu nhiên quanh nhà (wander_radius).
## Tới nơi, bị chặn (tường / vực, quái bay không bao giờ bị chặn) hoặc đi quá lâu thì về Idle chờ.

## Thời gian tối đa cho một chặng, phòng khi kẹt vào vật cản mà RayCast không thấy.
const MAX_LEG_TIME := 6.0
## Bỏ qua kiểm tra bị chặn ngay đầu chặng: RayCast cần một frame vật lý để quay theo hướng mới.
const BLOCK_GRACE := 0.15

var _point := Vector3.ZERO
var _time := 0.0

func _enter() -> void:
	var e := enemy()
	_point = _pick_point(e)
	_time = 0.0
	if e.anim_run != "":
		obj.change_animation(e.anim_run)

func _update(delta: float) -> void:
	var e := enemy()
	if can_see_player():
		change_state(fsm.states.chase)
		return
	if not e.can_wander():
		change_state(fsm.states.idle)
		return

	_time += delta
	var arrived := move_to_point(_point)
	var blocked := _time > BLOCK_GRACE and e.is_path_blocked()
	if arrived or blocked or _time > MAX_LEG_TIME:
		if blocked and not arrived and e.has_method(&"on_path_blocked"):
			e.on_path_blocked()           # LandEnemy: nhớ hướng bị chặn → chặng sau quay đầu
		_finish_leg(e)

## Điểm đến của chặng này.
func _pick_point(e: EnemyCharacter) -> Vector3:
	if not e.patrol_points.is_empty():
		e.patrol_index = e.patrol_index % e.patrol_points.size()
		return e.patrol_points[e.patrol_index].global_position
	return e.random_wander_point()

## Kết thúc chặng: chuyển sang điểm tuần kế tiếp (nếu có), rồi đứng chờ.
func _finish_leg(e: EnemyCharacter) -> void:
	if not e.patrol_points.is_empty():
		e.patrol_index = (e.patrol_index + 1) % e.patrol_points.size()
	change_state(fsm.states.idle)
