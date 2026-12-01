# res://scripts/area/flag_barrier.gd
class_name FlagBarrier
extends StaticBody3D

## Hàng rào vật lý vô hình (chặn cổng thành, lối vào khu vực bị phong tỏa...).
## Tự động tắt va chạm ngay khi cờ unlock_flag trong WorldState được bật.

@export var unlock_flag: String = ""

var _default_layer: int = 1


func _ready() -> void:
	_default_layer = collision_layer
	EventBus.flag_changed.connect(_on_flag_changed)
	_sync_state()


func _on_flag_changed(flag_name: String, _value: Variant) -> void:
	if flag_name == unlock_flag:
		_sync_state()


func _sync_state() -> void:
	var unlocked: bool = unlock_flag != "" and WorldState.is_set(unlock_flag)
	collision_layer = 0 if unlocked else _default_layer
	for child in get_children():
		if child is CollisionShape3D:
			(child as CollisionShape3D).set_deferred("disabled", unlocked)
