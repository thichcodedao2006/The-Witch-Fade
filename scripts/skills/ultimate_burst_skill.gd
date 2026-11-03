# res://skills/core/ultimate_burst_skill.gd
class_name UltimateBurstSkill
extends SkillInstance

## Ulti tỏa ra quanh người dùng:
## quái đứng hình + dừng hình → thế giới tối (người dùng vẫn sáng) → vòng báo quanh người dùng
## → hết tối, quái hoạt động lại → spawn cột theo từng vòng tỏa ra từ tâm, rung camera mỗi vòng.
## Mỗi cột tự gây đòn độc lập.

## Vòng báo quanh người dùng trong lúc tối (tùy chọn).
@export var telegraph_scene: PackedScene
## Scene một cột (gốc là JunglePillar).
@export var pillar_scene: PackedScene

@export_group("Nhịp điện ảnh (giây thật)")
@export var freeze_time := 0.15
@export var dim_amount := 0.75
@export var dim_fade := 0.15
@export var dark_time := 0.6
## Quái đứng hình thêm bao lâu sau khi màn hình sáng lại (để cột kịp trồi lên trúng).
@export var enemy_freeze_extra := 0.1

@export_group("Bố trí cột")
## Bán kính vòng cột đầu tiên (mét). Bán kính ngoài cùng lấy từ area_size.
@export var first_ring := 2.0
## Khoảng cách giữa các vòng (mét).
@export var ring_spacing := 2.0
## Khoảng cách giữa hai cột trên cùng một vòng (mét).
@export var pillar_spacing := 2.8
## Thời gian để cột tỏa hết bán kính (giây).
@export var spread_time := 0.6
@export var shake_strength := 0.12

func _execute(level: int, dir: Vector3, _target: Vector3) -> void:
	var origin := caster.global_position
	var dark_total := freeze_time + dark_time + dim_fade
	caster.lock_movement(dark_total + dim_fade + spread_time)

	# 0. Mọi quái đứng hình suốt màn tối
	get_tree().call_group(Constants.Groups.ENEMY, &"freeze", dark_total + enemy_freeze_extra)

	# 1. Dừng hình, tối dần
	ScreenFX.dim_world(dim_amount, dim_fade)
	await ScreenFX.hitstop(freeze_time)

	# 2. Vòng báo quanh người dùng (bloom → loop)
	var telegraph: SkillEntity = null
	if telegraph_scene:
		telegraph = spawn_entity(telegraph_scene, origin, level, dir)
	await ScreenFX.wait_real(dark_time)
	ScreenFX.undim(dim_fade)
	if not _alive():
		_finish_telegraph(telegraph)
		return

	# 3. Spawn cột theo từng vòng tỏa ra
	var radius := data.get_area_size(level).x
	var r := first_ring
	var last := 0.0
	while r <= radius:
		var at := r / radius * spread_time
		if at > last:
			await get_tree().create_timer(at - last, false).timeout
			last = at
			if not _alive():
				_finish_telegraph(telegraph)
				return
		_spawn_ring(origin, r, level, dir)
		r += ring_spacing

	# 4. Cột đã tỏa hết: vòng báo tàn đi
	_finish_telegraph(telegraph)

func _finish_telegraph(telegraph: SkillEntity) -> void:
	if is_instance_valid(telegraph) and telegraph.has_method("finish"):
		telegraph.finish()

func _spawn_ring(center: Vector3, r: float, level: int, dir: Vector3) -> void:
	var count := maxi(3, int(ceil(TAU * r / pillar_spacing)))
	var offset := randf() * TAU / count           # lệch mỗi vòng để cột không thẳng hàng
	for i in count:
		var angle := offset + TAU * i / count
		var pos := center + Vector3(cos(angle), 0.0, sin(angle)) * r
		spawn_entity(pillar_scene, pos, level, dir)
	get_tree().call_group(Constants.Groups.CAMERA_RIG, &"shake", shake_strength, 0.15)

func _alive() -> bool:
	return is_inside_tree() and is_instance_valid(caster)
