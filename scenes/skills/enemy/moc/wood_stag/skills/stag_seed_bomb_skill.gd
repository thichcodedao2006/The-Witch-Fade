class_name StagSeedBombSkill
extends WoodStagSkillBase

## GĐ1 · Bom Hạt: hất gạc ném bomb_count hạt vòng cung quanh người chơi (hạt đầu rơi đúng chỗ người
## chơi, các hạt sau rải trong vòng 1,2–3,6 m). Mỗi hạt chạm đất nảy mầm thành vỏ bào tử, nháy vòng báo
## fuse_time giây rồi nổ bán kính blast_radius + văng 6 mảnh lá ngắn.

@export var release_time := 0.25
@export var bomb_count := 5
@export var spread_min := 1.2
@export var spread_max := 3.6
@export var flight_time := 0.7
@export var flight_step := 0.06
@export var fuse_time := 1.4
@export var blast_radius := 1.1
@export var shard_count := 6
@export var shard_speed := 5.0
@export var shard_life := 0.35
@export var shard_power := 1.75
@export var pod_scale := 1.5
@export var after_wait := 0.9

func _run(_dir: Vector3, _target: Vector3) -> void:
	_face(_target_pos())
	_anim("throw")
	if not await _wait(release_time):
		return
	var center := _ground(_target_pos())
	var pts: Array[Vector3] = [center]
	while pts.size() < bomb_count:
		var a := randf() * TAU
		var r := _m(randf_range(spread_min, spread_max))
		pts.append(center + Vector3(cos(a), 0.0, sin(a)) * r)
	for i in pts.size():
		var t := flight_time + flight_step * i
		_ring(pts[i], _m(blast_radius), t)   # lúc bay: vòng nét đứt như lob() của artifact
		_lob(pts[i], t)
		_mine(pts[i], t)
	_shake(1.2)
	await _wait(after_wait)

## Hạt rơi → vỏ bào tử nảy mầm → nổ. Chạy độc lập với chiêu (chiêu xong hạt vẫn nổ).
func _mine(pos: Vector3, land_in: float) -> void:
	await get_tree().create_timer(land_in, false).timeout
	if not is_instance_valid(s):
		return
	var phase := _phase()
	AudioManager.play_at(&"stag_land_seed", pos)
	AudioManager.play_at(&"stag_small_tree_grow", pos)
	# Chờ nổ như mine() của artifact: mầm nhú (hạt + thân + lá) và vòng viền nhấp nháy, đĩa mờ lớn dần.
	StagFx.spawn(world(), "ART-SPROUT", phase, pos, _px(), fuse_time)
	var mk := StagMarker.new()
	world().add_child(mk)
	mk.pulse_ring(_ground(pos), _m(blast_radius), TELE_RING_COLORS[clampi(phase, 0, 2)], fuse_time)
	await get_tree().create_timer(fuse_time, false).timeout
	if not is_instance_valid(s) or (s.health and s.health.is_dead):
		return
	AudioManager.play_at(&"stag_bubble_explode", pos)
	StagFx.spawn_pooled(world(), "ART-HIT", phase, pos, _px())
	StagFx.spawn_pooled(world(), "ART-SPOREPOP", phase, pos, _px())   # vỏ bào tử bung (sporePod từ 1,25 s)
	# Nổ trên đất (groundBurst của artifact): vòng + vết nứt dán phẳng, cột sáng / bụi / mảnh billboard.
	StagFx.spawn_ground_pooled(world(), "ART-BURSTG", phase, Vector3(pos.x, s.global_position.y, pos.z), _px())
	StagFx.spawn_pooled(world(), "ART-BURSTA", phase, pos, _px())
	_blast(pos, _m(blast_radius), data.get_power(_level))
	ScreenFX.shake(1.5)
	var none: Array[StatusData] = []
	for i in shard_count:
		var d := Vector3.FORWARD.rotated(Vector3.UP, TAU * i / shard_count)
		_shoot("LEAF", &"crown", d, shard_speed, shard_speed * shard_life, shard_power, 1.2, true, none,
			pos + Vector3.UP * CHEST)
