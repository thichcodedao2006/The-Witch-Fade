class_name CloudShadowOverlay
extends MeshInstance3D

## Giữ vùng chiếu bóng mây (BoxMesh) luôn bao quanh vị trí theo dõi trên mặt phẳng XZ,
## giữ cố định độ cao Y để phủ qua mọi tầng địa hình cao/thấp.
@export var target: Node3D
@export var follow_target_y: bool = false
@export var fixed_y: float = 10.0
@export var hover_height: float = 1.3

func _ready() -> void:
	# Điện thoại: lớp này tính lại hình mây cho từng điểm ảnh trên cả màn hình, tốn 27% thời gian mỗi khung trên Samsung A51.
	if MobileWeb.active():
		visible = false
		queue_free()
		return
	if not target:
		target = get_tree().get_first_node_in_group(&"player") as Node3D

func _process(_delta: float) -> void:
	if is_instance_valid(target):
		global_position.x = target.global_position.x
		global_position.z = target.global_position.z
		global_position.y = (target.global_position.y + hover_height) if follow_target_y else fixed_y
	else:
		var p := get_tree().get_first_node_in_group(&"player") as Node3D
		if p:
			target = p
