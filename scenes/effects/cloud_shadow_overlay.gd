class_name CloudShadowOverlay
extends MeshInstance3D

## Giữ tấm overlay bóng mây luôn bao quanh vùng camera nhìn thấy.
@export var target: Node3D
@export var hover_height: float = 1.3

func _ready() -> void:
	if not target:
		target = get_tree().get_first_node_in_group(&"player") as Node3D

func _process(_delta: float) -> void:
	if is_instance_valid(target):
		global_position.x = target.global_position.x
		global_position.z = target.global_position.z
		global_position.y = target.global_position.y + hover_height
	else:
		var p := get_tree().get_first_node_in_group(&"player") as Node3D
		if p:
			target = p
