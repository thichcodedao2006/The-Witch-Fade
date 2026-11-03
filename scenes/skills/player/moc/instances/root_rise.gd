# res://skills/moc/MOC-02_root_bind/root_rise.gd
extends SkillEntity

## Rễ trồi lên của Rễ Trói: trồi → gây đòn + Trói mọi quái trong vùng (rung + dừng hình)
## → đứng đúng bằng thời gian Trói → hạ xuống (quái được thả).
## Kích thước theo cấp: bật Scale With Level, dựng scene theo bán kính cấp thấp nhất.

@export var root_status: StatusData
## Hiệu ứng thêm ở Lv2 (Ký Sinh).
@export var leech_status_lv2: StatusData

@export_group("Cảm giác trúng đòn")
## Dừng hình khi rễ trúng ít nhất một mục tiêu (giây thật). 0 = không dừng.
@export var hitstop_time := 0.08
@export var shake_strength := 0.08
@export var shake_time := 0.12

@export_group("Tên animation")
@export var anim_rise: StringName = &"rise"
@export var anim_hold: StringName = &"hold"
@export var anim_sink: StringName = &"wither"

@export_group("Node trong scene")
@export var hit_area: HitArea3D
@export var roots: AnimatedSprite3D

func _ready() -> void:
	var d := data as AreaSkillData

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
		shake_camera(shake_strength, shake_time)
		if hitstop_time > 0.0:
			ScreenFX.hitstop(hitstop_time)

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
