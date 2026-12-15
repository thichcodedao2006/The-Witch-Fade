class_name CavePuzzlePedestal
extends Node3D

## Bệ đá giải đố cánh cửa cổ trong Hang động Người giữ lễ (MQ-MOC-06B).
## Bấm E để xoay vòng 4 biểu tượng sinh trưởng:
##   0: Hạt giống → 1: Nảy mầm → 2: Cây non → 3: Cây trưởng thành

signal symbol_changed(pedestal_index: int, symbol_value: int)

const SYMBOL_NAMES := ["Hạt giống", "Nảy mầm", "Cây non", "Cây trưởng thành"]

@export var pedestal_index: int = 0
@export_range(0, 3) var initial_symbol: int = 0
@export var symbol_textures: Array[Texture2D] = []

@export_group("Tham chiếu Node")
@export var interactable: Interactable
@export var symbol_sprite: Sprite3D
@export var glow_light: OmniLight3D

var current_symbol: int = 0
var locked: bool = false

var _base_sprite_y: float = 1.48
var _tween: Tween


func _ready() -> void:
	if symbol_sprite != null:
		_base_sprite_y = symbol_sprite.position.y
	if interactable != null:
		if not interactable.interacted.is_connected(_on_interacted):
			interactable.interacted.connect(_on_interacted)
	set_symbol(initial_symbol, false)


func set_symbol(value: int, animate: bool = true) -> void:
	current_symbol = posmod(value, 4)
	_refresh_visual()
	if animate:
		_play_turn_feedback()


func set_locked(is_locked: bool) -> void:
	locked = is_locked
	if interactable != null:
		interactable.enabled = not locked
		if locked:
			interactable.hide_interact()
	if glow_light != null:
		glow_light.light_color = Color(0.36, 1.0, 0.62) if locked else Color(0.62, 0.92, 0.72)
		glow_light.light_energy = 1.15 if locked else 0.45


func _on_interacted(_by: Node3D) -> void:
	if locked:
		return
	set_symbol(current_symbol + 1, true)
	symbol_changed.emit(pedestal_index, current_symbol)


func _refresh_visual() -> void:
	if symbol_sprite != null and current_symbol < symbol_textures.size() and symbol_textures[current_symbol] != null:
		symbol_sprite.texture = symbol_textures[current_symbol]
	if interactable != null and not locked:
		var romans: Array[String] = ["I", "II", "III", "IV"]
		var rom: String = romans[clampi(pedestal_index, 0, 3)]
		interactable.prompt_text = "Xoay bệ %s (%s)" % [rom, SYMBOL_NAMES[current_symbol]]


func _play_turn_feedback() -> void:
	if _tween != null and _tween.is_valid():
		_tween.kill()
	if symbol_sprite == null:
		return
	_tween = create_tween()
	_tween.tween_property(symbol_sprite, "position:y", _base_sprite_y + 0.14, 0.10).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_tween.parallel().tween_property(symbol_sprite, "scale", Vector3(1.18, 1.18, 1.18), 0.10)
	_tween.tween_property(symbol_sprite, "position:y", _base_sprite_y, 0.14).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_tween.parallel().tween_property(symbol_sprite, "scale", Vector3.ONE, 0.14)
	if glow_light != null:
		var ltw := create_tween()
		ltw.tween_property(glow_light, "light_energy", 1.35, 0.08)
		ltw.tween_property(glow_light, "light_energy", 0.45, 0.25)
