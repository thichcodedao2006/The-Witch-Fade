# res://enemies/core/states/return_home.gd   (tên node: ReturnHome)
extends EnemyState

## Quay về chỗ đặt ban đầu, không để ý người chơi trên đường về (tránh bị kéo qua lại ở mép leash).
## Tới nhà: bỏ mục tiêu, quái trung tính bình tĩnh lại, rồi về Idle.
## Không về tới được (kẹt sau tường, mép vực) quá MAX_TIME: coi như đã về, nhận chỗ hiện tại làm nhà.

const ARRIVE_DISTANCE := 0.5
const MAX_TIME := 8.0
## Bỏ qua kiểm tra bị chặn ngay đầu: RayCast cần một frame vật lý để quay theo hướng mới.
const BLOCK_GRACE := 0.15

var _time := 0.0

func _enter() -> void:
	_time = 0.0
	var e := enemy()
	if e.anim_run != "":
		obj.change_animation(e.anim_run)

func _update(delta: float) -> void:
	var e := enemy()
	_time += delta

	if move_to_point(e.home_position, ARRIVE_DISTANCE):
		_arrive(e)
		return

	var stuck := _time > BLOCK_GRACE and e.is_path_blocked()
	if stuck or _time > MAX_TIME:
		if e.data == null or not e.data.strict_leash:
			e.home_position = e.global_position       # không về được: nhận chỗ hiện tại làm nhà
		_arrive(e)

func _arrive(e: EnemyCharacter) -> void:
	e.reset_at_home()
	change_state(fsm.states.idle)
