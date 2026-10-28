class_name SkillAimIndicator
extends Node3D

## Vùng chỉ báo khi người chơi giữ phím skill: vòng tầm quanh người dùng,
## vòng tròn tại điểm nhắm (CIRCLE) hoặc dải chữ nhật xoay theo hướng nhắm (LINE).
## Các mesh có kích thước đơn vị (bán kính 1, dài 1) và được scale theo SkillData.area_size.
## Do SkillCaster tạo và điều khiển; không đọc input.

@export var height_offset := 0.06

@onready var _range: MeshInstance3D = $Range
@onready var _circle: Node3D = $Circle
@onready var _line: Node3D = $Line

var _shape: SkillData.AreaShape = SkillData.AreaShape.NONE
var _size := Vector2.ZERO
var _range_m := 0.0

func _ready() -> void:
	top_level = true
	hide_indicator()

func show_for(data: SkillData, level: int) -> void:
	_shape = data.area_shape
	_size = data.get_area_size(level)
	_range_m = data.target_range
	_range.visible = _range_m > 0.0
	_circle.visible = _shape == SkillData.AreaShape.CIRCLE
	_line.visible = _shape == SkillData.AreaShape.LINE
	visible = true

func hide_indicator() -> void:
	visible = false

## origin: chân người dùng · dir: hướng nhắm (XZ, đã chuẩn hóa) · target: tâm vùng CIRCLE.
func update_aim(origin: Vector3, dir: Vector3, target: Vector3) -> void:
	var lift := Vector3.UP * height_offset
	if _range.visible:
		_range.global_transform = Transform3D(Basis.from_scale(Vector3.ONE * _range_m), origin + lift)
	if _circle.visible:
		_circle.global_transform = Transform3D(Basis.from_scale(Vector3(_size.x, 1.0, _size.x)), target + lift)
	if _line.visible:
		# Mesh dải kéo dài theo +Z local; looking_at(-dir) quay +Z về phía dir.
		var rot := Basis.looking_at(-dir, Vector3.UP) * Basis.from_scale(Vector3(_size.y, 1.0, _size.x))
		_line.global_transform = Transform3D(rot, origin + lift)
