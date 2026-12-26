class_name SkillPreview
extends Node3D

## Gốc của mọi cảnh xem trước chiêu (hiện trong TWFSkillPreviewPanel, bảng Kỹ năng).
## Chỉ vẽ HÌNH: không người dùng, không va chạm, không sát thương, không âm thanh.
## Thêm chiêu mới: tạo lớp con ghi đè _build(), tạo scene, gán vào SkillData.preview_scene.
##
## _build() lên lịch bằng at(giây, hàm) và trả về độ dài một vòng; hết vòng thì dọn sạch rồi chạy lại.
## Sổ mở là game tạm dừng, nên KHÔNG dùng create_timer(x, false) hay _physics_process ở đây:
## dùng at() và tween của node (chạy theo process_mode ALWAYS của sổ).

@export_group("Khung nhìn")
## Điểm camera nhìn vào (m).
@export var view_center := Vector3.ZERO
## Khoảng cách camera (m). Lớn hơn = thấy rộng hơn.
@export var view_distance := 18.0
## Nghỉ giữa hai vòng (giây).
@export var loop_gap := 0.7

var data: SkillData
var level := 1

## Bản SkillInstance KHÔNG vào cây, chỉ để đọc scene / SpriteFrames / thông số hình của chiêu thật.
var _source: SkillInstance
var _time := 0.0
var _length := 0.0
var _events: Array[Dictionary] = []
var _borrowed: Array[Node] = []

## Gọi TRƯỚC khi thêm vào cây.
func setup(p_data: SkillData, p_level: int) -> void:
	data = p_data
	level = p_level

func _ready() -> void:
	if data and data.scene:
		_source = data.scene.instantiate() as SkillInstance
	if _source == null:
		push_warning("%s: chiêu chưa có 'scene' nên không xem trước được" % name)
		set_process(false)
		return
	_restart()

func _exit_tree() -> void:
	if is_instance_valid(_source):
		_source.free()
	_source = null
	_free_borrowed()

func _process(delta: float) -> void:
	_time += delta
	while not _events.is_empty() and _events[0].time <= _time:
		var e: Dictionary = _events.pop_front()
		(e.call as Callable).call()
	if _time >= _length:
		_restart()

## Lớp con ghi đè: lên lịch một vòng, trả về độ dài vòng (giây).
func _build() -> float:
	return 1.0

func at(time: float, callback: Callable) -> void:
	_events.append({"time": time, "call": callback})

func _restart() -> void:
	for c in get_children():
		c.queue_free()
	_free_borrowed()
	_time = 0.0
	_events.clear()
	_length = maxf(_build(), 0.1) + loop_gap
	_events.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.time < b.time)

# =================== Helper ===================

## Sinh hiệu ứng chạy một lần (OneShotEffect…) và tự gỡ sau life giây.
## Không dựa vào lifetime của OneShotEffect vì timer đó đứng khi game tạm dừng.
func spawn_effect(scene: PackedScene, pos: Vector3, life: float) -> void:
	if scene == null:
		return
	var fx := scene.instantiate() as Node3D
	add_child(fx)
	fx.position = pos
	fx.create_tween().tween_callback(fx.queue_free).set_delay(life)

## Dựng scene vùng / đạn của chiêu thật nhưng KHÔNG cho vào cây (nên _ready() của nó không chạy,
## không gây đòn): chỉ để đọc thông số hoặc lấy bớt node hình bằng adopt(). Tự gỡ khi hết vòng.
func borrow(scene: PackedScene) -> Node:
	if scene == null:
		return null
	var n := scene.instantiate()
	_borrowed.append(n)
	return n

## Chuyển một node hình từ scene đã borrow() sang cảnh xem trước.
func adopt(node: Node) -> void:
	node.owner = null
	if node.get_parent():
		node.get_parent().remove_child(node)
	add_child(node)

func _free_borrowed() -> void:
	for n in _borrowed:
		if is_instance_valid(n):
			n.free()
	_borrowed.clear()

## Chạy step(k) với k từ 0 → 1 trong time giây. Tween gắn với node nên node mất là dừng.
func animate(node: Node, time: float, step: Callable) -> Tween:
	var tw := node.create_tween()
	tw.tween_method(step, 0.0, 1.0, maxf(time, 0.01))
	return tw
