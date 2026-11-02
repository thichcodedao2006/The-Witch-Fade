# res://interaction/interactor.gd
class_name Interactor
extends Area3D

## Gắn trên Player. Chạm vùng Interactable thì hiện gợi ý, rời ra thì ẩn, bấm E thì tương tác.

@export var interact_action: StringName = &"interact"

var current: Interactable = null

func _ready() -> void:
	area_entered.connect(_on_area_entered)
	area_exited.connect(_on_area_exited)

func _on_area_entered(area: Area3D) -> void:
	if area.has_method("show_interact"):
		current = area
		area.show_interact()

func _on_area_exited(area: Area3D) -> void:
	if area != current:
		return
	area.hide_interact()
	current = null
	# Còn vật khác trong tầm thì chuyển sang nó
	for a in get_overlapping_areas():
		if a != area and a.has_method("show_interact"):
			_on_area_entered(a)
			return

func _unhandled_input(event: InputEvent) -> void:
	if current and event.is_action_pressed(interact_action):
		get_viewport().set_input_as_handled()
		current.interact(owner as Node3D)
