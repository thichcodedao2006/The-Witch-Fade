# res://interaction/test/sign_post.gd
extends Node3D

## Vật thử đơn giản nhất: bấm E thì in nội dung ra Output.

@export_multiline var text := "Làng Đông — phía tây là Làng Tây."
@export var prompt := "Đọc"

@onready var _interactable: Interactable = $Interactable

func _ready() -> void:
	$Interactable.interacted.connect(func(_by): print(text))
