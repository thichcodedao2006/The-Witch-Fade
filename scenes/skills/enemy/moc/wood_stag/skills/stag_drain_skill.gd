class_name StagDrainSkill
extends WoodStagSkillBase

## GĐ2 · Hút Sinh Lực (drain() của artifact): diễn anim beam, nối dây năng lượng từ miệng boss tới ngực
## người chơi. Sau arm_time giây dây sáng lên và cứ tick giây hút một lần: người chơi nhận power của tres,
## boss hồi heal_amount máu. Dây kéo dài tối đa duration giây; người chơi chạy xa hơn break_dist
## (mét artifact) thì dây đứt.
## Chiêu chỉ giữ boss arm_time giây (lúc gồng); sau đó dây chạy nền, boss vẫn ra các đòn khác bình thường.

@export var arm_time := 0.6
@export var tick := 0.5
@export var duration := 3.6
@export var break_dist := 6.5
@export var heal_amount := 20.0
## Điểm cuối dây trên người chơi: cao chest_px (px artifact) so với chân (artifact: 40).
@export var chest_px := 40.0

func _run(_dir: Vector3, _target: Vector3) -> void:
	_face(_target_pos())
	_anim("beam")
	_tether()
	await _wait(arm_time)

## Dây hút: chạy độc lập với chiêu; tắt khi hết giờ, đứt dây, người chơi chết, boss chết / chuyển GĐ.
func _tether() -> void:
	var tether := StagTether.make(world(), _phase(), s.vfx_pixel_size)
	var t := 0.0
	var tk := tick
	while t < duration:
		if not _alive():
			break
		var player := _target_node()
		if player == null or _flat_dist(player.global_position, s.global_position) >= _m(break_dist):
			break
		var hp := player.get_node_or_null(^"HealthComponent") as HealthComponent
		if hp and hp.is_dead:
			break
		var chest := player.global_position + Vector3.UP * chest_px * 1.2 * s.vfx_pixel_size
		tether.set_points(_mouth_pos(), chest)
		tether.active = t > arm_time
		if tether.active:
			tk -= get_physics_process_delta_time()
			if tk <= 0.0:
				tk = tick
				if _blast(player.global_position, 0.4, data.get_power(_level)) > 0 and s.health:
					s.health.heal(heal_amount)
		await get_tree().physics_frame
		t += get_physics_process_delta_time()
	if is_instance_valid(tether):
		tether.queue_free()

func _alive() -> bool:
	return not _cancelled and is_instance_valid(s) and not (s.health and s.health.is_dead) \
		and not s.is_phase_shifting()
