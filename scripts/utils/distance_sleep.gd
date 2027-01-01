## Cho quái và NPC ở xa và ngoài màn hình ngủ: tắt xử lý (AI, vật lý, animation) tới khi người chơi lại gần.
## GameManager tạo node này. File này không được nhắc tới autoload để test chạy được ở chế độ -s.
class_name DistanceSleep
extends Node

## Nhân vật vào nhóm này thì được xét; phải có can_sleep(), is_asleep(), set_asleep().
const GROUP := &"distance_sleep"
const INTERVAL := 0.25
## Trong tầm này thì luôn thức, kể cả khi ở ngoài màn hình (quái phát hiện và đuổi trong khoảng 24 m).
const NEAR := 28.0
## Thức trước khi lọt vào hình chừng này mét, và ngủ khi đã ra khỏi hình chừng này mét. Hỏi camera chứ không dùng một
## bán kính cố định: phía dưới màn hình chỉ thấy 14 m, còn góc trên thấy 41 m (màn 16:9) tới 47 m (điện thoại 21:9).
const WAKE_MARGIN := 5.0
const SLEEP_MARGIN := 9.0
## Chưa có camera thì xét theo khoảng cách.
const FALLBACK_WAKE := 48.0
const FALLBACK_SLEEP := 55.0

## Trả về người chơi hiện tại, hoặc null khi chưa có (menu, đang đổi khu).
var find_player: Callable
## Trả về true khi mọi nhân vật phải thức (cutscene, hội thoại đang giữ thế giới).
var keep_all_awake: Callable

var _timer := 0.0


func _physics_process(delta: float) -> void:
	_timer -= delta
	if _timer > 0.0:
		return
	_timer = INTERVAL
	var player := find_player.call() as Node3D
	if player != null:
		update_group(get_tree(), player.global_position, keep_all_awake.call(), get_viewport().get_camera_3d())


## Trạng thái ngủ tiếp theo. Mốc để ngủ xa hơn mốc để thức, nên đứng ngay ranh giới không ngủ / thức liên tục.
static func next_state(asleep: bool, pos: Vector3, center: Vector3, camera: Camera3D, can_sleep: bool) -> bool:
	if not can_sleep:
		return false
	var d := pos - center
	d.y = 0.0
	var distance := d.length()
	if camera == null:
		return distance > (FALLBACK_WAKE if asleep else FALLBACK_SLEEP)
	if distance <= (NEAR if asleep else NEAR + SLEEP_MARGIN - WAKE_MARGIN):
		return false
	# Kéo vị trí về phía người chơi đúng bằng lề rồi mới hỏi camera; xét cả chân lẫn đầu.
	var p := pos - d * ((WAKE_MARGIN if asleep else SLEEP_MARGIN) / distance)
	return not (camera.is_position_in_frustum(p) or camera.is_position_in_frustum(p + Vector3.UP * 2.0))


static func update_group(tree: SceneTree, center: Vector3, all_awake: bool, camera: Camera3D = null) -> void:
	for c in tree.get_nodes_in_group(GROUP):
		var asleep: bool = c.is_asleep()
		var next := not all_awake and next_state(asleep, (c as Node3D).global_position, center, camera, c.can_sleep())
		if next != asleep:
			c.set_asleep(next)
