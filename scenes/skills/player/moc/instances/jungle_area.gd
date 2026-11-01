# res://skills/moc/MOC-09_forest_burst/jungle_area.gd
class_name JungleArea
extends SkillEntity

## Vòng báo của ulti Rừng Gai Trỗi Dậy:
## ring_bloom (xuất hiện) → ring_loop (chờ, lặp) → bộ thi triển gọi finish() → ring_fade → biến mất.
## Có giới hạn thời gian an toàn: nếu không ai gọi finish() thì tự tàn sau max_lifetime.

@export var ring: AnimatedSprite3D

@export_group("Tên animation")
@export var anim_bloom: StringName = &"ring_bloom"
@export var anim_loop: StringName = &"ring_loop"
@export var anim_fade: StringName = &"ring_fade"

## Tự tàn sau bao lâu nếu bộ thi triển không gọi finish() (phòng khi ulti bị ngắt giữa chừng).
@export var max_lifetime := 6.0

var _finishing := false

func _ready() -> void:
	get_tree().create_timer(max_lifetime, false).timeout.connect(finish)

	await _play_and_wait(anim_bloom)
	if _finishing:
		return
	if ring.sprite_frames.has_animation(anim_loop):
		ring.play(anim_loop)

## Bộ thi triển gọi khi muốn vòng tàn đi.
func finish() -> void:
	if _finishing or not is_inside_tree():
		return
	_finishing = true
	if ring.sprite_frames.has_animation(anim_fade):
		await _play_and_wait(anim_fade)
	queue_free()

func _play_and_wait(anim: StringName) -> void:
	if ring.sprite_frames and ring.sprite_frames.has_animation(anim):
		ring.play(anim)
		await ring.animation_finished
