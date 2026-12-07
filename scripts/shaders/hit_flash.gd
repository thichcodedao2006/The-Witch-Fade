# res://scripts/shaders/hit_flash.gd
@tool
class_name HitFlash
extends Node

@export var sprite: Sprite3D:
	set(value):
		if sprite and sprite.texture_changed.is_connected(_sync_texture):
			sprite.texture_changed.disconnect(_sync_texture)
		sprite = value
		if is_node_ready():
			_bind()
@export var duration := 0.12

var _material: ShaderMaterial
var _tween: Tween

func _ready() -> void:
	_bind()

## Lấy material của Sprite3D và nghe signal đổi texture.
## Chạy cả trong Editor để preview animation đổi spritesheet hiển thị đúng.
func _bind() -> void:
	_material = null
	if sprite == null:
		if not Engine.is_editor_hint():
			push_warning("HitFlash: chưa gán Sprite3D")
		return
	_material = sprite.material_override as ShaderMaterial
	if _material == null:
		if not Engine.is_editor_hint():
			push_warning("HitFlash: Sprite3D chưa có ShaderMaterial hit_flash")
		return
	_sync_texture()
	if not sprite.texture_changed.is_connected(_sync_texture):
		sprite.texture_changed.connect(_sync_texture)

## Chép texture hiện tại của Sprite3D vào uniform sprite_texture của shader.
func _sync_texture() -> void:
	if _material and sprite and sprite.texture:
		_material.set_shader_parameter("sprite_texture", sprite.texture)

func flash() -> void:
	if Engine.is_editor_hint() or _material == null:
		return
	if _tween and _tween.is_valid():
		_tween.kill()
	_material.set_shader_parameter("flash_amount", 1.0)
	_tween = create_tween()
	_tween.tween_method(
		func(v: float): _material.set_shader_parameter("flash_amount", v),
		1.0, 0.0, duration)

## Tắt chớp trắng ngay (quái được sinh lại).
func reset() -> void:
	if _tween and _tween.is_valid():
		_tween.kill()
	if _material:
		_material.set_shader_parameter("flash_amount", 0.0)
