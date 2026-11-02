# res://interaction/interactable.gd
class_name Interactable
extends Area3D

## Gắn lên vật tương tác được. Vật chứa nối signal interacted để quyết định làm gì.

signal interacted(by: Node3D)

## Chữ gợi ý, vd. "Nói chuyện", "Nhặt", "Đọc".
@export var prompt_text := "Tương tác"
## Điểm hiện gợi ý (Marker3D trên đầu vật). Trống: dùng chính vùng này.
@export var prompt_marker: Node3D
@export var enabled := true

func show_interact() -> void:
	if enabled:
		EventBus.interact_prompt_shown.emit(prompt_marker if prompt_marker else self, prompt_text)

func hide_interact() -> void:
	EventBus.interact_prompt_hidden.emit()

func interact(by: Node3D) -> void:
	if enabled:
		interacted.emit(by)
