class_name StagPetalStormSkill
extends WoodStagSkillBase

## GĐ3 · Bão Cánh Hoa (chiêu đặc biệt, petalStorm của artifact): diễn shockwave, lốc cánh hoa
## (ART-PETALSTORM, lặp) bám quanh thân storm_life giây. Trong fire_time giây, mỗi ring_interval giây bắn
## một vòng ring_count cánh hoa (ART-PETAL) ra mọi hướng, chừa khe ring_gap cánh liền nhau; khe dời
## gap_shift cánh và cả vòng xoay ring_turn rad mỗi vòng → xoắn ốc kiểu bullet hell. Cánh hoa xuyên qua
## (pierce). Tốc độ / tầm theo mét của artifact (đổi qua _m()). Sát thương mỗi cánh = power của tres.

@export var fire_time := 4.0
@export var ring_interval := 0.38
@export var ring_count := 16
@export var ring_gap := 3
@export var gap_shift := 3
@export var ring_turn := 0.2
## Cánh hoa sinh cách boss (m), tốc độ (m/s) và thời gian bay (s).
@export var spawn_dist := 1.1
@export var petal_speed := 4.5
@export var petal_life := 2.6
@export var petal_scale := 1.0
## Lốc cánh hoa quanh thân (artifact: sc 1.3, 4,3 s).
@export var storm_scale := 1.3
@export var storm_life := 4.3
@export var after_wait := 0.5

func _run(_dir: Vector3, _target: Vector3) -> void:
	_face(_target_pos())
	_anim("shockwave")
	var storm := StagFx.make("ART-PETALSTORM", _phase(), _px(storm_scale))
	if storm:
		storm.no_depth_test = true          # lốc bao quanh thân, không bị thân che
		s.add_child(storm)
		storm.position = s.sprite.position if s.sprite else Vector3.ZERO
		storm.play(&"play")
		_spawned.append(storm)
		StagFx.fade_out(storm, storm_life, 0.3)
	_sfx_follow(&"stag_wind_blowing", true, storm_life, 0.3)
	var none: Array[StatusData] = []
	var left := fire_time
	var k := 0
	while left > 0.0:
		var gap := (k * gap_shift) % ring_count
		var off := k * ring_turn
		for i in ring_count:
			if (i - gap + ring_count) % ring_count < ring_gap:
				continue
			var a := off + TAU * i / ring_count
			var d := Vector3(cos(a), 0.0, sin(a))
			_shoot("ART-PETAL", &"crown", d, petal_speed, petal_speed * petal_life, data.get_power(_level),
				petal_scale, true, none, s.global_position + d * _m(spawn_dist))
		k += 1
		if not await _wait(ring_interval):
			return
		left -= ring_interval
	await _wait(after_wait)
