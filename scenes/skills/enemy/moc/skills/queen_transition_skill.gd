class_name QueenTransitionSkill
extends QueenSkillBase

## Chuyển GĐ "Tổ Vỡ" (QueenAttackState cast khi vừa sang Phase 2, không nằm trong danh sách đòn):
## 1,3 s rung + nứt tăng dần (vòng cam đầy dần r 4 m) → nổ tầng Mạnh r 4 m
## → đổi sprite sang phase2 + bật aura (q.apply_phase_visual) → gầm.

@export var burst_frames: SpriteFrames
@export var build_time := 1.3
@export var blast_radius := 4.0
@export var roar_time := 0.9
## Tiếng vỏ nứt răng rắc trong lúc tụ lực: phát ở các mốc này (giây, tính từ đầu chiêu), to dần.
@export var crack_times: PackedFloat32Array = [0.1, 0.45, 0.75, 0.98, 1.16]

func _run(_dir: Vector3, _target: Vector3) -> void:
	_face(_target_pos())
	_anim("hurt")
	var center := _on_ground(q.global_position)
	_circle(center, blast_radius, COL_ORANGE, build_time)
	var glow := _charge(sting_height + 0.5, &"red", build_time, 2.0)
	_play_shell_cracks()
	var t := 0.0
	while t < build_time:
		ScreenFX.rumble(1.0 + 5.0 * t / build_time, 0.12)
		if randf() < 0.45:
			_crack(center, blast_radius * t / build_time)
		if not await _wait(0.1):
			return
		t += 0.1
	if glow:
		glow.queue_free()

	AudioManager.play_at(&"queen_shell_break", q.global_position)
	_blast(center, blast_radius, data.get_power(_level), data.get_knockback(_level), [], &"red")
	_shock(center, blast_radius * 0.6, &"white")
	_star(q.global_position + Vector3.UP * 1.2, 2.0)
	QueenFx.debris(world(), center, &"dirt", 12, 9.0)
	QueenFx.debris(world(), center, &"chitin", 10, 7.0)
	# Quầng nổ tầng Mạnh (r × 3) màu #ff7a3d chạy 1 lần rồi tắt, không giữ lại.
	# Blend cộng trên sàn sáng → alpha thấp hơn spec (a 1) để không phủ trắng cả đấu trường.
	QueenFx.glow(world(), &"p_glow_ground", center, 0.35, blast_radius * 3.0, Color(1.0, 0.48, 0.24, 0.35))
	_vfx_once(&"burst", q.global_position + Vector3.UP * 1.2, burst_frames, 1.6)
	_juice(3)
	q.apply_phase_visual()
	_anim("enrage")
	await _wait(roar_time)
	_anim(q.anim_idle)

## Vỏ nứt dần: mỗi mốc trong crack_times kêu 1 tiếng "crack", tiếng sau to và gắt hơn tiếng trước.
func _play_shell_cracks() -> void:
	var prev := 0.0
	for i in crack_times.size():
		var at := crack_times[i]
		if at > prev and not await _wait(at - prev):
			return
		prev = maxf(prev, at)
		if not _ok():
			return
		var k := float(i) / maxf(crack_times.size() - 1, 1)
		var p := AudioManager.play_at(&"queen_shell_crack", q.global_position)
		if p:
			p.volume_db += lerpf(-4.0, 3.0, k)
			p.pitch_scale *= lerpf(1.0, 1.15, k)

## Vết nứt ngẫu nhiên quanh boss (fx_crack_0..2), sống tới lúc nổ + 1 s.
func _crack(center: Vector3, r: float) -> void:
	var a := randf() * TAU
	var p := center + Vector3(cos(a), 0.0, sin(a)) * randf_range(0.3, maxf(r, 0.5))
	var c := QueenFx.ground(world(), StringName("fx_crack_%d" % randi_range(0, 2)), p, 0.0, 0.0, 0.0, &"", randf() * TAU)
	if c:
		c.stop()
		c.scale *= 1.5
		QueenFx.fade_out(c, build_time + 1.0, 0.5)

func cancel() -> void:
	# Bị hủy giữa chừng vẫn phải đổi sang hình GĐ2.
	if is_instance_valid(q) and not (q.health and q.health.is_dead):
		q.apply_phase_visual()
	super.cancel()
