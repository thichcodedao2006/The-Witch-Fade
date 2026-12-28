## Gợi ý tương tác (phím F) bám theo một Node3D trong thế giới.
extends Control
class_name TWFInteractPrompt

## Cộng thêm vào điểm neo. Để 0 khi vật đã có prompt_marker (PromptPoint) đặt sẵn.
@export var world_offset := Vector3.ZERO
@onready var key: Label = $Panel/Row/Key/Label
@onready var action: Label = $Panel/Row/Text/Action
@onready var target_name: Label = $Panel/Row/Text/Target
var target: Node3D

func _ready() -> void:
	_refresh_key()
	TWFSettings.add_keybind_listener(_refresh_key)

## Cảm ứng: bỏ ô phím, người chơi chạm thẳng vào khung.
func _refresh_key() -> void:
	(key.get_parent() as CanvasItem).visible = not TWFTouch.is_active()

func show_for(t: Node3D, action_text: String, name_text: String, key_text := "F") -> void:
	target = t
	key.text = key_text
	action.text = action_text
	target_name.text = name_text
	target_name.visible = name_text != ""
	visible = true

func _process(_d: float) -> void:
	if not visible or target == null or not is_instance_valid(target):
		return
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var p := target.global_position + world_offset
	if cam.is_position_behind(p):
		return
	var screen := cam.unproject_position(p)          # tọa độ màn hình (480×270)
	# Prompt nằm trong Root đang bị scale: đổi tọa độ màn hình sang hệ tọa độ của cha
	var parent := get_parent() as CanvasItem
	var local := parent.get_global_transform().affine_inverse() * screen if parent else screen
	position = local - Vector2(size.x * 0.5, size.y) * scale  # cân giữa, đáy ô chạm điểm neo
