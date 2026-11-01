# res://skills/moc/MOC-09_forest_burst/pillar.gd
class_name JunglePillar
extends SkillEntity

## Một cột rễ của Rừng Gai Trỗi Dậy: trồi lên → gây đòn mọi quái trong vùng của cột
## → đứng đúng bằng thời gian Trói → hạ xuống → biến mất.
## Mỗi cột gây đòn độc lập: quái đứng trong vùng của nhiều cột sẽ trúng nhiều lần.

@export var root_status: StatusData
@export var thorn_status: StatusData
@export var thorn_stacks := 3
## Gây đòn sau khi bắt đầu trồi bao lâu (khớp frame cột vươn lên).
@export var hit_delay := 0.05

@export_group("Tên animation")
@export var anim_rise: StringName = &"rise"
@export var anim_hold: StringName = &"hold"
@export var anim_sink: StringName = &"sink"

@export_group("Node trong scene")
@export var hit_area: HitArea3D
@export var sprite: AnimatedSprite3D

func _ready() -> void:
	var d := data as AreaSkillData

	# Hiệu ứng: Trói + Gai, thời gian Trói theo control_duration
	var statuses: Array[StatusData] = []
	if root_status:
		statuses.append(root_status)
	if thorn_status:
		for i in thorn_stacks:
			statuses.append(thorn_status)
	if d:
		statuses = d.apply_control_duration(statuses, level)
	setup_hit_area(hit_area, data.get_power(level), statuses)

	# 1. Trồi lên, gây đòn khi cột vươn tới
	sprite.play(anim_rise)
	await wait(hit_delay)
	await wait_physics()
	if not still_valid():
		return
	hit_area.hit_once()

	# 2. Đứng đúng bằng thời gian Trói (đã tính cả lúc trồi)
	var hold: float = d.get_control_duration(level) if d else 2.0
	var rise_time := SkillEntity.anim_length(sprite, anim_rise)
	if sprite.is_playing():
		await sprite.animation_finished
	if not still_valid():
		return
	if sprite.sprite_frames.has_animation(anim_hold):
		sprite.play(anim_hold)
	await wait(hold - rise_time)
	if not still_valid():
		return

	# 3. Hạ xuống
	if sprite.sprite_frames.has_animation(anim_sink):
		sprite.play(anim_sink)
	else:
		sprite.play_backwards(anim_rise)
	await sprite.animation_finished
	queue_free()
