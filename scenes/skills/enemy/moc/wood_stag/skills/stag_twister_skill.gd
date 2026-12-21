class_name StagTwisterSkill
extends WoodStagSkillBase

## GĐ2 · Lốc Cỏ (twister / tornado của artifact): gầm (anim enrage) + rung, sau windup_time gọi
## tornado_count cơn lốc ở hai bên boss (lệch ±spawn_angle rad so với hướng người chơi, cách spawn_dist).
## Mỗi cơn sống life giây: đuổi theo người chơi chase_speed m/s kèm lắc lư wobble; người chơi trong
## pull_radius bị hút về tâm pull_speed m/s (trừ lúc đang lướt / bị đẩy lùi); trong hit_radius thì nhận
## power của tres, mỗi hit_tick giây một lần. Khoảng cách / tốc độ theo mét của artifact (đổi qua _m()).

@export var windup_time := 0.5
@export var shake_amount := 3.0
@export var tornado_count := 2
@export var spawn_angle := 1.3
@export var spawn_dist := 1.8
@export var life := 5.0
@export var chase_speed := 1.8
@export var wobble := 0.8
@export var pull_radius := 2.0
@export var pull_speed := 1.3
@export var hit_radius := 0.8
@export var hit_tick := 0.4
## Hình lốc ART-TORNADO (vẽ lại từ mh_vfx.js). Artifact luôn dùng bản GĐ2 (tornado_phase 1).
@export var tornado_phase := 1
@export var tornado_scale := 1.0
## Nâng hình lốc (px sheet) để vết nứt / bụi dưới chân không bị sàn che (sheet có 21 px dưới điểm neo).
@export var lift_px := 24.0
@export var fade_in := 0.3
@export var fade_out := 0.4
@export var after_wait := 0.6

func _run(_dir: Vector3, _target: Vector3) -> void:
	_face(_target_pos())
	_anim("enrage")
	_shake(shake_amount)
	if not await _wait(windup_time):
		return
	var d := _dir_to(_target_pos())
	for i in tornado_count:
		var side := -1.0 if i % 2 == 0 else 1.0
		var ang := side * spawn_angle * (1 + (i >> 1))
		_tornado(_ground(s.global_position + _rot(d, ang) * _m(spawn_dist)))
	await _wait(after_wait)

## Một cơn lốc. Chạy độc lập với chiêu (chiêu xong lốc vẫn đuổi tới hết life); chiêu bị hủy thì tắt.
func _tornado(pos: Vector3) -> void:
	var spr := StagFx.make("ART-TORNADO", tornado_phase, _px(tornado_scale))
	if spr == null:
		return
	world().add_child(spr)
	var lift := Vector3.UP * _px(tornado_scale) * lift_px
	spr.global_position = pos + lift
	spr.modulate.a = 0.0
	spr.play(&"play")
	_sfx_follow_node(&"stag_wind_hurricane", spr, true, life, fade_out)   # tiếng lốc bám theo từng cơn
	var t := 0.0
	var tk := 0.0
	while t < life:
		await get_tree().physics_frame
		if not is_instance_valid(spr):
			return
		if not _alive():
			spr.queue_free()
			return
		var dt := get_physics_process_delta_time()
		t += dt
		var player := _target_node()
		var to := Vector3.ZERO
		var dist := 1.0
		if player:
			to = player.global_position - pos
			to.y = 0.0
			dist = maxf(to.length(), 0.001)
			to /= dist
		pos += (to * _m(chase_speed) + Vector3(cos(t * 3.0), 0.0, sin(t * 2.3)) * _m(wobble)) * dt
		spr.global_position = pos + lift
		spr.modulate.a = clampf(t / fade_in, 0.0, 1.0) if t < fade_in \
			else clampf((life - t) / fade_out, 0.0, 1.0)
		if player == null:
			continue
		if dist < _m(pull_radius) and _can_pull(player):
			(player as CharacterBody3D).move_and_collide(-to * _m(pull_speed) * dt)
		tk -= dt
		if dist < _m(hit_radius) and tk <= 0.0:
			if _blast(pos, _m(hit_radius), data.get_power(_level)) > 0:
				tk = hit_tick
	if is_instance_valid(spr):
		spr.queue_free()

## Không hút khi người chơi đang lướt hoặc đang bị đẩy lùi (trạng thái hurt), như artifact.
func _can_pull(p: Node3D) -> bool:
	if not (p is CharacterBody3D):
		return false
	if p.has_method("_is_dashing") and p.call("_is_dashing"):
		return false
	var f = p.get("fsm")
	if f and f.current_state and f.current_state == f.states.get("hurt"):
		return false
	return true

func _alive() -> bool:
	return not _cancelled and is_instance_valid(s) and not (s.health and s.health.is_dead)
