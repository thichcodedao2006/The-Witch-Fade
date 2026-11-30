## Gợi ý tương tác (phím E) bám theo một Node3D trong thế giới.
extends Control
class_name TWFInteractPrompt

@export var world_offset := Vector3(0, 2.2, 0)
@onready var key: Label = $Panel/Row/Key/Label
@onready var action: Label = $Panel/Row/Text/Action
@onready var target_name: Label = $Panel/Row/Text/Target
var target: Node3D

func show_for(t: Node3D, action_text: String, name_text: String, key_text := "E") -> void:
	target = t
	key.text = key_text
	action.text = action_text
	target_name.text = name_text
	target_name.visible = name_text != ""
	visible = true

func _process(_d: float) -> void:
	if not visible or target == null or not is_instance_valid(target): return
	var cam := get_viewport().get_camera_3d()
	if cam == null: return
	var p := target.global_position + world_offset
	if cam.is_position_behind(p): return
	# unproject trả về pixel viewport; đổi sang toạ độ khung thiết kế của Root.
	var local := TWFUI.screen_to_local(get_parent() as CanvasItem, cam.unproject_position(p))
	position = local - Vector2(size.x * 0.5, size.y)
