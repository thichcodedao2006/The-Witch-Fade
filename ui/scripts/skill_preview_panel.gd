## Khung "Xem trước" cạnh bảng thông tin kỹ năng: chạy SkillData.preview_scene trong một thế giới 3D riêng.
## Chỉ có cảnh khi đang mở; đóng là gỡ cảnh ngay nên không chạy ngầm.
## Viewport tắt physics interpolation: camera và hình đặt trong _process, bật lên là lệch ở khung đầu.
extends Control
class_name TWFSkillPreviewPanel

## Cùng góc nghiêng và fov với camera trong game (game_camera.tscn).
const CAM_PITCH := -30.0
const CAM_FOV := 25.0

@onready var title: Label = $Header/Name
@onready var world: SubViewport = $View/Viewport
@onready var camera: Camera3D = $View/Viewport/Camera3D

var _preview: SkillPreview
var _data: SkillData
var _level := 0

func _ready() -> void:
	visible = false
	camera.fov = CAM_FOV
	visibility_changed.connect(_on_visibility_changed)

func open(data: SkillData, level: int, at: Vector2) -> void:
	close()
	if data == null or data.preview_scene == null:
		return
	_preview = data.preview_scene.instantiate() as SkillPreview
	if _preview == null:
		push_warning("%s: gốc preview_scene không phải SkillPreview" % data.id)
		return
	_data = data
	_level = level
	title.text = "Xem trước · Cấp %d" % level
	position = at
	visible = true
	# Đặt camera trước: hình lá xoay theo camera ngay khi vào cây.
	var b := Basis(Vector3.RIGHT, deg_to_rad(CAM_PITCH))
	camera.transform = Transform3D(b, _preview.view_center + b.z * _preview.view_distance)
	_preview.setup(data, level)
	world.add_child(_preview)

func close() -> void:
	if is_instance_valid(_preview):
		_preview.queue_free()
	_preview = null
	_data = null
	visible = false

func is_showing(data: SkillData, level: int) -> bool:
	return visible and _data != null and _data == data and _level == level

## Sổ đóng / lật trang: trang cha ẩn thì cũng gỡ cảnh.
func _on_visibility_changed() -> void:
	if _preview and not is_visible_in_tree():
		close()
