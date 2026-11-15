# res://assets/ui/damage_numbers/damage_number_spawner.gd  → Autoload tên "DamageNumbers"
extends Node

const SCENE: PackedScene = preload("res://scenes/ui/damage_number.tscn")
const POOL_SIZE := 24
## Độ cao đầu mặc định khi mục tiêu không có node HeadPoint.
const DEFAULT_HEAD_HEIGHT := 1.2
const STACK_WINDOW := 0.15        # các số trúng cùng mục tiêu trong 0,15 s sẽ xếp chồng
const STACK_STEP := 0.3           # mỗi số xếp cao hơn số trước bao nhiêu (mét)

const COLORS := {
	Constants.Element.NONE: Color.WHITE,
	Constants.Element.HOA: Color(1.0, 0.45, 0.2),
	Constants.Element.MOC: Color(0.55, 0.75, 0.35),
	Constants.Element.KIM: Color(0.85, 0.85, 0.9),
	Constants.Element.THUY: Color(0.4, 0.7, 1.0),
	Constants.Element.THO: Color(0.8, 0.65, 0.4),
}

var _free: Array[Label3D] = []
var _recent := {}                 # target -> { "time": giây, "count": số đã hiện }

func _ready() -> void:
	for i in POOL_SIZE:
		_free.append(_create())
	EventBus.damage_dealt.connect(_on_damage_dealt)

func _on_damage_dealt(target: Node, result: DamageResult) -> void:
	var number := _borrow()
	number.show_number(
		result.amount,
		COLORS.get(result.packet.element, Color.WHITE),
		result.is_reaction(),
		_get_head_position(target, result) + _stack_offset(target),
		_get_side(target, result))

## Vị trí đầu: node HeadPoint của mục tiêu nếu có, không thì độ cao mặc định.
func _get_head_position(target: Node, result: DamageResult) -> Vector3:
	if target is Node3D:
		var head := target.get_node_or_null("HeadPoint") as Node3D
		if head:
			return head.global_position
		return target.global_position + Vector3.UP * DEFAULT_HEAD_HEIGHT
	return result.packet.hit_position + Vector3.UP * DEFAULT_HEAD_HEIGHT

## Hướng bay ngang theo trục ngang của màn hình, ra xa người đánh.
## Không biết người đánh (vd. Thiêu đốt theo thời gian) thì chọn ngẫu nhiên.
func _get_side(target: Node, result: DamageResult) -> Vector3:
	var cam := get_viewport().get_camera_3d()
	var right := cam.global_basis.x if cam else Vector3.RIGHT
	right.y = 0.0
	right = right.normalized()

	var amount := randf_range(-1.0, 1.0)
	var source := result.packet.source as Node3D
	if target is Node3D and source and is_instance_valid(source):
		var d: float = (target.global_position - source.global_position).dot(right)
		if absf(d) > 0.05:
			amount = signf(d) * randf_range(0.6, 1.0)
	return right * amount

func _borrow() -> Label3D:
	if _free.is_empty():
		return _create()
	return _free.pop_back()

func _create() -> Label3D:
	var number: Label3D = SCENE.instantiate()
	add_child(number)
	number.finished.connect(_on_number_finished)
	return number

func _on_number_finished(number: Label3D) -> void:
	_free.append(number)
	
func _stack_offset(target: Node) -> Vector3:
	var now := Time.get_ticks_msec() / 1000.0
	var entry: Dictionary = _recent.get(target, {"time": -1.0, "count": 0})
	if now - float(entry.time) > STACK_WINDOW:
		entry.count = 0
	entry.time = now
	var count: int = entry.count
	var offset: Vector3 = Vector3.UP * STACK_STEP * count
	entry.count = count + 1
	_recent[target] = entry
	return offset
