class_name QueenSpikeRainSkill
extends QueenSkillBase

## Chiêu 2 GĐ2 · Mưa gai Thu lưới:
## tâm lưới = chỗ người chơi lúc cast. 3 lượt × 15 gai rơi trên vòng 7 m → 4 m → 1,6 m (lưới siết dần),
## mỗi gai báo 0,8 s rồi cắm xuống (nổ nhỏ). Lượt cuối gai cắm lại 1 s.

@export var rings: Array[float] = [7.0, 4.0, 1.6]
@export var spikes_per_ring := 15
@export var spike_radius := 0.8
@export var warn_time := 0.8
@export var wave_gap := 0.35
@export var planted_time := 1.0

func _run(_dir: Vector3, _target: Vector3) -> void:
	var center := _on_ground(_target_pos())
	_face(center)
	for w in rings.size():
		_anim("summon")
		var pts: Array[Vector3] = []
		var a0 := randf() * TAU
		var net := _marker()
		if net:
			net.net_ring(center, rings[w], warn_time)
		for i in spikes_per_ring:
			var a := a0 + TAU * i / spikes_per_ring
			var p := center + Vector3(cos(a), 0.0, sin(a)) * rings[w]
			pts.append(p)
			_circle(p, spike_radius, COL_POISON, warn_time)
			_drop_spike(p)
		_play_sword_appear(center, warn_time * 0.35)
		if not await _wait(warn_time):
			return
		var last := w == rings.size() - 1
		var hit := AudioManager.play_at(&"queen_sword_impact", center)
		if hit and last:
			hit.volume_db += 2.0          # lượt cuối: kiếm cắm lại, nặng hơn
			hit.pitch_scale *= 0.9
		for p in pts:
			_blast(p, spike_radius, data.get_power(_level), data.get_knockback(_level), [], &"poison")
			QueenFx.once(world(), &"fx_droplet_splat_poison", _on_ground(p), 2.0)
			if last:
				_stake(p)
		_juice(2 if last else 1)
		if not await _wait(wave_gap):
			return
	await _wait(planted_time)
	_anim(q.anim_idle)

## Cả vòng kiếm hiện ra cùng lúc (sau delay giây) → 1 tiếng laser_sword cho cả lượt.
func _play_sword_appear(center: Vector3, delay: float) -> void:
	if delay > 0.0 and not await _wait(delay):
		return
	AudioManager.play_at(&"queen_laser_sword", center + Vector3.UP * 3.0)

## Gai mưa rơi thẳng từ trên cao trong 65% cuối thời gian báo.
func _drop_spike(p: Vector3) -> void:
	var s := QueenFx.make(&"spr_spike_rain")
	world().add_child(s)
	s.scale = Vector3.ONE * 1.6
	var ground := _on_ground(p)
	s.global_position = ground + Vector3.UP * 13.0
	s.visible = false
	var tw := s.create_tween()
	tw.tween_interval(warn_time * 0.35)
	tw.tween_callback(s.show)
	tw.tween_property(s, "global_position", ground, warn_time * 0.65).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	tw.tween_callback(s.queue_free)
	_spawned.append(s)

## Gai cắm đợt cuối: đứng planted_time rồi nứt, vỡ.
func _stake(p: Vector3) -> void:
	var s := QueenFx.make(&"spr_spike_stake")
	world().add_child(s)
	s.global_position = _on_ground(p)
	s.scale = Vector3.ONE * 1.5
	s.frame = 0
	var tw := s.create_tween()
	tw.tween_interval(planted_time)
	tw.tween_callback(func() -> void: s.frame = 1)
	tw.tween_interval(0.12)
	tw.tween_callback(func() -> void:
		QueenFx.burst(world(), &"p_shard_poison", s.global_position + Vector3.UP * 0.8, 8, 4.0, 0.6, -16.0, 2.0)
		s.queue_free())
