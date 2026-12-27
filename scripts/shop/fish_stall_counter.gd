class_name FishStallCounter
extends Node

## Chỗ cân cá trước sạp. Bấm F thì mở giao diện bán cá (FishStallBinder trên HUD nghe EventBus.fish_stall_opened).

@export var interactable: Interactable


func _ready() -> void:
	interactable.interacted.connect(_on_interacted)
	EventBus.fish_stall_closed.connect(func() -> void: interactable.enabled = true)


func _on_interacted(_by: Node3D) -> void:
	interactable.enabled = false      # đang mở giao diện thì ẩn lời nhắc, đóng lại mới hiện
	EventBus.fish_stall_opened.emit()
