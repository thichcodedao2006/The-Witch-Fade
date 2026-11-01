# res://skills/moc/MOC-04_spike_trap/spike_area.gd
class_name SpikeArea
extends Node3D

## Nền bãi gai nằm phẳng: chạy animation xuất hiện (Autoplay hoặc anim_appear) → chuyển sang idle.
## Không tự biến mất: SpikeTrap gọi fade_out() khi bãi tàn.

## Phát khi đã xuất hiện xong và chuyển sang idle.
signal appeared

@export var sprite: AnimatedSprite3D
@export var anim_appear: StringName = &"spawn"
@export var anim_idle: StringName = &"idle"
## Thời gian mờ dần khi bãi tàn (giây).
@export var fade_time := 0.4

var is_idle := false

func _ready() -> void:
	# Autoplay đã chạy animation xuất hiện từ trước; nếu chưa thì tự chạy
	if not sprite.is_playing() and sprite.sprite_frames.has_animation(anim_appear):
		sprite.play(anim_appear)
	if sprite.animation == anim_appear and sprite.is_playing():
		await sprite.animation_finished
	if sprite.sprite_frames.has_animation(anim_idle):
		sprite.play(anim_idle)
	is_idle = true
	appeared.emit()

## Mờ dần. SpikeTrap await hàm này rồi mới xóa bãi.
func fade_out() -> void:
	var tween := create_tween()
	tween.tween_property(sprite, "modulate:a", 0.0, fade_time)
	await tween.finished
