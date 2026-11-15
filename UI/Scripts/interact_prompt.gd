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
	visible = true

func _process(_d: float) -> void:
	if not visible or target == null: return
	var cam := get_viewport().get_camera_3d()
	if cam == null: return
	var p := target.global_position + world_offset
	if cam.is_position_behind(p): return
	position = cam.unproject_position(p) - Vector2(size.x * 0.5, size.y)
