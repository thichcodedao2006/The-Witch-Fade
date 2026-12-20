class_name StagLeechSeedSkill
extends WoodStagSkillBase

## GĐ1 · Hạt Ký Sinh: hất gạc ném 1 hạt vòng cung (0,8 s) từ đỉnh đầu vào chỗ người chơi đứng lúc ném.
## Vòng báo tại điểm rơi. Hạt rơi trúng (người chơi trong bán kính) → Ký Sinh (hút máu, hồi cho boss)
## + rễ quấn chân (SNARE) trên người chơi. Lướt giũ hạt do hiệu ứng Ký Sinh tự xử lý.

@export var leech_status: StatusData
## Rễ quấn chân khi hạt rơi trúng (root.tres: khóa di chuyển 1,5 s).
@export var root_status: StatusData
@export var release_time := 0.25
@export var flight_time := 0.8
@export var hit_radius := 0.9
## Bán kính vòng báo (m artifact, đổi qua _m()): artifact vẽ vòng nét đứt 0,8 m tại điểm rơi.
@export var tele_radius := 0.8
@export var seed_scale := 1.0
@export var snare_scale := 1.6
@export var after_wait := 0.6

func _run(_dir: Vector3, _target: Vector3) -> void:
	_face(_target_pos())
	_anim("throw")
	if not await _wait(release_time):
		return
	var to := _ground(_target_pos())
	_ring(to, _m(tele_radius), flight_time)
	_lob(to, flight_time, seed_scale)
	_shake(1.0)
	if not await _wait(flight_time):
		return
	AudioManager.play_at(&"stag_land_seed", to)
	var statuses: Array[StatusData] = []
	if leech_status:
		statuses.append(leech_status)
	if root_status:
		statuses.append(root_status)
	if _blast(to, _m(hit_radius) + 0.3, data.get_power(_level), 0.0, statuses) > 0:
		var t := _target_node()
		if t:
			var snare := _fx("SNARE", t.global_position, snare_scale, false, 1.8)
			if snare:
				snare.reparent(t)
	# Nện đất khi hạt rơi: vòng xung kích + vết nứt dán phẳng trên đất, bụi / mảnh văng billboard.
	_fx_ground_once("ART-SLAMG", to)
	_fx_once("ART-SLAMA", to)
	await _wait(after_wait)
