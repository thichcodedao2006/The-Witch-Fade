class_name StagBoomerangLeafSkill
extends WoodStagSkillBase

## GĐ2 · Lá Hồi Chuyển (boomerang của artifact): quét gạc, lốc lá xanh quanh thân storm_life giây; ở
## release_time bắn leaf_count lá từ đỉnh đầu theo quạt rộng (mỗi lá lệch leaf_spread rad). Sau
## return_delay giây lá bị kéo ngược về boss (gia tốc return_accel, hãm return_damp mỗi frame 60 fps),
## lá về sát boss (catch_radius) sau catch_time giây thì biến mất. Né cả lượt đi lẫn lượt về.
## Lá trúng người chơi thì biến mất như artifact. Sát thương mỗi lá = power của tres.

@export var release_time := 0.25
@export var storm_life := 0.9
## Lốc lá ART-LEAFSTORM; artifact luôn dùng bản xanh GĐ1 (storm_phase 0) cho chiêu này.
@export var storm_phase := 0
@export var storm_scale := 1.0
@export var leaf_count := 7
@export var leaf_spread := 0.35
@export var leaf_speed := 9.0
@export var leaf_life := 2.6
@export var leaf_scale := 1.6
@export var trail_width_px := 5.0
@export var return_delay := 0.55
@export var return_accel := 22.0
@export var return_damp := 0.985
@export var catch_radius := 1.0
@export var catch_time := 1.0
@export var after_wait := 0.4

func _run(_dir: Vector3, _target: Vector3) -> void:
	_face(_target_pos())
	_anim("antler_swipe")
	var storm := StagFx.spawn(world(), "ART-LEAFSTORM", storm_phase, s.global_position, _px(storm_scale),
		false, storm_life)
	if storm:
		storm.no_depth_test = true   # lốc bao quanh thân, không bị thân che
		_spawned.append(storm)
	_sfx_follow(&"stag_wind_blowing", true, storm_life, 0.25)
	if not await _wait(release_time):
		return
	var d := _dir_to(_target_pos())
	var none: Array[StatusData] = []
	var leaves: Array[StagProjectile] = []
	var gens: Array[int] = []
	for i in leaf_count:
		var a := (i - (leaf_count - 1) * 0.5) * leaf_spread
		# Tầm để rộng: lá tự hủy theo leaf_life / khi về tới boss (do _steer quản lý).
		var p := _shoot("LEAF", &"crown", _rot(d, a), leaf_speed, leaf_speed * leaf_life * 2.0,
			data.get_power(_level), leaf_scale, false, none)
		if p == null:
			continue
		leaves.append(p)
		gens.append(p.pool_gen)
		if p.sprite:
			var tr := StagSeedTrail.follow(world(), p.sprite, _phase(), s.vfx_pixel_size)
			if tr:
				tr.width_px = trail_width_px
	_shake(1.5)
	_steer(leaves, gens)
	await _wait(after_wait)

## Lái lá quay về boss. Chạy độc lập với chiêu (chiêu xong lá vẫn bay về); chiêu bị hủy thì xóa lá.
func _steer(leaves: Array[StagProjectile], gens: Array[int]) -> void:
	var t := 0.0
	while t < leaf_life:
		await get_tree().physics_frame
		var dt := get_physics_process_delta_time()
		t += dt
		if _cancelled or not is_instance_valid(s) or (s.health and s.health.is_dead):
			break
		var home := s.global_position
		var alive := false
		for i in leaves.size():
			var p = leaves[i]
			if not StagProjectile.is_live(p, gens[i]):   # trúng / hết tầm / đã về kho
				continue
			alive = true
			if t <= return_delay:
				continue
			var to: Vector3 = home - p.global_position
			to.y = 0.0
			var dist: float = to.length()
			if dist > 0.001:
				p._velocity += to / dist * _m(return_accel) * dt
			p._velocity *= pow(return_damp, dt * 60.0)
			if dist < _m(catch_radius) and t > catch_time:
				p.despawn()
		if not alive:
			return
	for i in leaves.size():
		if StagProjectile.is_live(leaves[i], gens[i]):
			leaves[i].despawn()
