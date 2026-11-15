# res://assets/ui/hud/interact_prompt.gd
class_name InteractPrompt
extends PanelContainer

## Gợi ý tương tác: bám theo một Marker3D trong thế giới, nằm cân giữa phía trên nó.

@export var label: Label

var _anchor: Node3D

func _ready() -> void:
	visible = false
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func show_at(anchor: Node3D, text: String) -> void:
	_anchor = anchor
	label.text = text
	reset_size()
	visible = true

func hide_prompt() -> void:
	visible = false
	_anchor = null

func _process(_delta: float) -> void:
	if not visible:
		return
	if not is_instance_valid(_anchor):
		hide_prompt()
		return
	var cam := get_viewport().get_camera_3d()
	if cam == null or cam.is_position_behind(_anchor.global_position):
		return
	var screen := cam.unproject_position(_anchor.global_position)
	position = (screen - Vector2(size.x * 0.5, size.y)).round()
