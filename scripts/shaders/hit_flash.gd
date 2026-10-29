# res://components/hit_flash.gd
class_name HitFlash
extends Node

@export var sprite: Sprite3D
@export var duration := 0.12

var _material: ShaderMaterial
var _tween: Tween

func _ready() -> void:
	if sprite == null:
		push_warning("HitFlash: chưa gán Sprite3D")
		return
	_material = sprite.material_override as ShaderMaterial
	if _material == null:
		push_warning("HitFlash: Sprite3D chưa có ShaderMaterial hit_flash")
		return
	_material.set_shader_parameter("sprite_texture", sprite.texture)

func flash() -> void:
	if _material == null:
		return
	if _tween and _tween.is_valid():
		_tween.kill()
	_material.set_shader_parameter("flash_amount", 1.0)
	_tween = create_tween()
	_tween.tween_method(
		func(v: float): _material.set_shader_parameter("flash_amount", v),
		1.0, 0.0, duration)
