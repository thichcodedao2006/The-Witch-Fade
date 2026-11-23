## Ấn giao kèo (năng lượng) + khung tiền, góc dưới trái.
extends Control
class_name TWFPactGold

@export var sigil_base: Texture2D
@export var sigil_full: Texture2D
@onready var ring: TextureProgressBar = $Pact/Ring
@onready var sigil: TextureRect = $Pact/Sigil
@onready var counter: Label = $Pact/Counter/Label

func set_pact(cur: int, required: int) -> void:
	ring.max_value = required
	ring.value = cur
	counter.text = "%d/%d" % [cur, required]
	sigil.texture = sigil_full if cur >= required else sigil_base
	sigil.size = sigil.texture.get_size()
	sigil.position = (Vector2($Pact.size.x, $Pact.size.x) - sigil.size) * 0.5
