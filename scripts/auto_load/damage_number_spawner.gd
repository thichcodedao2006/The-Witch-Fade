# res://ui/damage_numbers/damage_number_spawner.gd  → Autoload tên "DamageNumbers"
extends Node

const SCENE: PackedScene = preload("res://scenes/ui/damage_number.tscn")
const POOL_SIZE := 24
const HEIGHT_OFFSET := 0.5
const RANDOM_SPREAD := 0.25

const COLORS := {
	Constants.Element.NONE: Color.WHITE,
	Constants.Element.HOA: Color(1.0, 0.45, 0.2),
	Constants.Element.MOC: Color(0.55, 0.75, 0.35),
	Constants.Element.KIM: Color(0.85, 0.85, 0.9),
	Constants.Element.THUY: Color(0.4, 0.7, 1.0),
	Constants.Element.THO: Color(0.8, 0.65, 0.4),
}

var _free: Array[Label3D] = []

func _ready() -> void:
	for i in POOL_SIZE:
		_free.append(_create())
	EventBus.damage_dealt.connect(_on_damage_dealt)

func _on_damage_dealt(target: Node, result: DamageResult) -> void:
	var number := _borrow()
	var pos := _get_spawn_position(target, result) + Vector3(
		randf_range(-RANDOM_SPREAD, RANDOM_SPREAD), 0.0, 0.0)
	number.show_number(
		result.amount,
		COLORS.get(result.packet.element, Color.WHITE),
		result.is_reaction(),
		pos)

## Lấy một label đang rảnh. Hết thì tạo thêm, pool tự lớn lên khi cần.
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

func _get_spawn_position(target: Node, result: DamageResult) -> Vector3:
	if result.packet.hit_position != Vector3.ZERO:
		return result.packet.hit_position + Vector3.UP * HEIGHT_OFFSET
	if target is Node3D:
		return target.global_position + Vector3.UP * HEIGHT_OFFSET
	return Vector3.ZERO
