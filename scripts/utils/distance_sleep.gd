## Cho quái và NPC ở xa người chơi ngủ: tắt xử lý (AI, vật lý, animation) tới khi người chơi lại gần.
## GameManager tạo node này. File này không được nhắc tới autoload để test chạy được ở chế độ -s.
class_name DistanceSleep
extends Node

## Nhân vật vào nhóm này thì được xét; phải có can_sleep(), is_asleep(), set_asleep().
const GROUP := &"distance_sleep"
## Góc màn hình nhìn xa nhất khoảng 41 m nên nhân vật luôn thức trước khi lọt vào hình.
const SLEEP_AT := 55.0
const WAKE_AT := 48.0
const INTERVAL := 0.25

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
		update_group(get_tree(), player.global_position, keep_all_awake.call())


## Khoảng giữa WAKE_AT và SLEEP_AT giữ nguyên trạng thái, để đứng ngay ranh giới không ngủ / thức liên tục.
static func next_state(asleep: bool, distance: float, can_sleep: bool) -> bool:
	return can_sleep and distance > (WAKE_AT if asleep else SLEEP_AT)


static func update_group(tree: SceneTree, center: Vector3, all_awake: bool) -> void:
	for c in tree.get_nodes_in_group(GROUP):
		var d: Vector3 = (c as Node3D).global_position - center
		d.y = 0.0
		var asleep: bool = c.is_asleep()
		var next := not all_awake and next_state(asleep, d.length(), c.can_sleep())
		if next != asleep:
			c.set_asleep(next)
