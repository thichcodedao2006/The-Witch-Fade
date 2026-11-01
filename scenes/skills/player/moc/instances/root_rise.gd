# res://skills/moc/MOC-02_root_bind/root_rise.gd
extends SkillEntity

## Rễ trồi lên của Rễ Trói: trồi → gây đòn + Trói mọi quái trong vùng
## → đứng đúng bằng thời gian Trói → hạ xuống (quái được thả).
## Đám rễ co giãn theo bán kính vùng: Lv2 vùng to hơn thì rễ to hơn.

@export var root_status: StatusData
## Hiệu ứng thêm ở Lv2 (Ký Sinh).
@export var leech_status_lv2: StatusData

@export_group("Kích thước")
## Đám rễ rộng bằng bao nhiêu phần đường kính vùng (0,8 = phủ 80% vòng).
@export_range(0.1, 2.0) var roots_cover := 0.8

@export_group("Tên animation")
@export var anim_rise: StringName = &"rise"
@export var anim_hold: StringName = &"hold"
@export var anim_sink: StringName = &"wither"

@export_group("Node trong scene")
@export var hit_area: HitArea3D
@export var roots: AnimatedSprite3D

func _ready() -> void:
	var d := data as AreaSkillData
	var radius := area_size().x

	var statuses: Array[StatusData] = []
	if root_status:
		statuses.append(root_status)
	if level >= 2 and leech_status_lv2:
		statuses.append(leech_status_lv2)
	if d:
		statuses = d.apply_control_duration(statuses, level)
	setup_hit_area(hit_area, data.get_power(level), statuses)

	# 1. Trồi lên, gây đòn mọi quái trong vùng
	roots.play(anim_rise)
	await wait_physics()
	if not still_valid():
		return
	if hit_area.hit_once() > 0:
		shake_camera(0.06, 0.1)

	# 2. Đứng đúng bằng thời gian Trói (đã tính cả lúc trồi)
	var hold: float = d.get_control_duration(level) if d else 1.5
	var rise_time := SkillEntity.anim_length(roots, anim_rise)
	await roots.animation_finished
	if not still_valid():
		return
	if roots.sprite_frames.has_animation(anim_hold):
		roots.play(anim_hold)
	await wait(hold - rise_time)
	if not still_valid():
		return

	# 3. Hạ xuống: quái vừa hết Trói
	if roots.sprite_frames.has_animation(anim_sink):
		roots.play(anim_sink)
	else:
		roots.play_backwards(anim_rise)
	await roots.animation_finished
	queue_free()
