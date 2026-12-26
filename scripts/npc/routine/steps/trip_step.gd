class_name TripStep
extends RoutineStep

## Một chuyến đi xa: đi hết path, làm lần lượt các RoutineStep con ở nơi đến, rồi đi ngược path về.
## Chỉ khởi hành khi đủ require_flags và mọi vật cản trong blockers đã bị phá.
## Bị ngắt giữa chừng (nói chuyện, quái) thì đi tiếp từ chặng đang dở. Từ lúc đường thông, NPC không ngủ dù
## ở xa người chơi, để vẫn lên đường và tới nơi. Không dùng spot / act_* của lớp cha.

enum Phase { HOME, GOING, STAYING, RETURNING }

const REACH := 0.8
## Không tiến thêm được chừng này giây mà lại ở ngoài khung hình thì đặt thẳng tới điểm kế.
const NO_PROGRESS_TIME := 6.0

@export var require_flags: Array[String] = []
## Vật chắn đường (vd. thân cây ở cầu). Hai cây có thể chung một cờ nên phải xét từng cây.
@export var blockers: Array[DestructibleObstacle] = []
## Các điểm từ làng nhà tới nơi đến, theo thứ tự.
@export var path: Array[Node3D] = []
## Lệch sang phải so với hướng đi (mét), để hai người không chồng lên nhau.
@export var lane_offset := 0.0
@export var go_anim := "carry_box"
@export var back_anim := "carry_box"

var _phase := Phase.HOME
var _point := 0
var _children: Array[RoutineStep] = []
var _child_index := 0
var _child: RoutineStep = null
var _village_home := Vector3.ZERO
var _best := INF
var _no_progress := 0.0

func _ready() -> void:
	for c in get_children():
		if c is RoutineStep:
			_children.append(c)

func begin(n: NPCCharacter) -> bool:
	if _phase == Phase.HOME:
		if path.is_empty() or randf() > chance or not _is_road_open():
			return false
		_village_home = n.home_position
		_set_phase(Phase.GOING)
	_reset_progress()
	return true

func update(n: NPCCharacter, delta: float) -> bool:
	match _phase:
		Phase.GOING:
			if _follow_path(n, delta, go_anim):
				_child_index = 0
				_set_phase(Phase.STAYING)
		Phase.STAYING:
			if _run_children(n, delta):
				_set_phase(Phase.RETURNING)
		Phase.RETURNING:
			if _follow_path(n, delta, back_anim):
				_set_phase(Phase.HOME)
				n.home_position = _village_home
				return true
	return false

func finish(n: NPCCharacter) -> void:
	n.stop_moving()
	if _child:
		_child.finish(n)
	_child = null

func keeps_awake() -> bool:
	return _phase != Phase.HOME or _is_road_open()

# =================== Bên trong ===================

func _is_road_open() -> bool:
	for f in require_flags:
		if not WorldState.is_set(f):
			return false
	for b in blockers:
		if is_instance_valid(b) and is_instance_valid(b.blocker_body) and b.blocker_body.collision_layer != 0:
			return false
	return true

func _set_phase(p: Phase) -> void:
	_phase = p
	_point = 0
	_reset_progress()

func _reset_progress() -> void:
	_best = INF
	_no_progress = 0.0

## Đi tới điểm kế trên path. true = đã tới điểm cuối.
func _follow_path(n: NPCCharacter, delta: float, anim: String) -> bool:
	var goal := _path_position(_point)
	n.move_to_point(goal, n.data.walk_speed if n.data else 1.5, REACH)
	n.play(anim if anim != "" else n.anim_walk)
	var distance := n.flat_distance(goal)
	if distance < _best - 0.05:
		_best = distance
		_no_progress = 0.0
	else:
		_no_progress += delta
		if _no_progress > NO_PROGRESS_TIME and not _is_on_screen(n) and not _is_on_screen(n, goal):
			n.global_position = goal
			distance = 0.0
	if distance > REACH:
		return false
	n.home_position = goal                       # gặp quái giữa đường: chạy quanh đây, không quay về tận làng
	_point += 1
	_reset_progress()
	return _point >= path.size()

func _path_position(i: int) -> Vector3:
	var last := path.size() - 1
	var going := _phase == Phase.GOING
	var here := path[i if going else last - i].global_position
	var other := path[mini(i + 1, last) if going else maxi(last - i - 1, 0)].global_position
	var dir := other - here
	if dir.length() < 0.01:
		dir = here - path[maxi(last - 1, 0) if going else mini(1, last)].global_position
	dir.y = 0.0
	return here + dir.normalized().cross(Vector3.UP) * lane_offset

func _run_children(n: NPCCharacter, delta: float) -> bool:
	if _child == null:
		while _child_index < _children.size() and not _children[_child_index].begin(n):
			_child_index += 1                    # chưa làm được (hết chỗ): bỏ qua
		if _child_index >= _children.size():
			return true
		_child = _children[_child_index]
	if _child.update(n, delta):
		_child.finish(n)
		_child = null
		_child_index += 1
	return false

func _is_on_screen(n: NPCCharacter, at := Vector3.INF) -> bool:
	var cam := n.get_viewport().get_camera_3d()
	var p := n.global_position if at == Vector3.INF else at
	return cam != null and (cam.is_position_in_frustum(p) or cam.is_position_in_frustum(p + Vector3.UP * 1.8))
