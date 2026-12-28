class_name ScorpionGrabSkill
extends ScorpionClawSkill

## SCORP-01 + SCORP-02 · Gắp giữ rồi chích độc: chụp trúng thì khóa mục tiêu (clamp_status), siết hold_time
## giây rồi đâm nọc hai nhát, nhát cuối bơm độc (poison_status). Chụp hụt thì đứng khựng tới hết recover.
## Bọ cạp bị khựng / choáng / chết giữa chừng: mục tiêu được thả ngay.
## EnemyAttack: recover >= anim "grab" + hold_time + anim "sting" (1,42 s).

@export var clamp_status: StatusData
@export var poison_status: StatusData
@export var hold_time := 0.35
## Giây tính từ đầu anim "sting" tới từng nhát đâm (khung 3 và 5 ở 14 fps).
@export var sting_times: Array[float] = [0.214, 0.357]
@export var sting_power := 5.0
## Vùng đánh cần vài frame vật lý mới báo trúng.
const CATCH_WINDOW := 0.08

func _execute(level: int, dir: Vector3, _target: Vector3) -> void:
	var e := caster as EnemyCharacter
	var flat := Vector3(dir.x, 0.0, dir.z).normalized()
	_play(e, attack_anim)
	var catch_at := hit_times[0]
	if not await _wait(e, catch_at):
		return
	var caught: Array[HurtArea3D] = []
	var entity := _strike(e, level, flat)
	if entity:
		(entity.get_node(^"HitArea3D") as HitArea3D).hitted.connect(
			func(area: Area3D) -> void: caught.append(area as HurtArea3D))
	if not await _wait(e, CATCH_WINDOW):
		return
	var victim: HurtArea3D = caught[0] if not caught.is_empty() else null
	var held := victim != null and _clamp(victim)
	var ok := await _wait(e, e.get_animation_length(attack_anim) - catch_at - CATCH_WINDOW)
	if held:
		ok = ok and await _squeeze(e, victim)
		if is_instance_valid(victim):
			victim.status.remove(clamp_status.id)
	if ok:
		e.play_anim(e.anim_idle)

## false: không khóa được (đã chết, đang miễn khóa, được cutscene bảo vệ).
func _clamp(victim: HurtArea3D) -> bool:
	if victim.status == null or victim.health.is_dead or CutsceneDirector.is_player_protected():
		return false
	victim.status.apply(clamp_status, caster)
	return victim.status.has_status(clamp_status.id)

func _squeeze(e: EnemyCharacter, victim: HurtArea3D) -> bool:
	_play(e, "hold")
	if not await _wait(e, hold_time):
		return false
	_play(e, "sting")
	var t := 0.0
	for i in sting_times.size():
		if not await _wait(e, sting_times[i] - t):
			return false
		t = sting_times[i]
		# Mục tiêu chết hoặc được gỡ khóa (cutscene) thì thôi đâm
		if not is_instance_valid(victim) or not victim.status.has_status(clamp_status.id):
			return true
		_sting(e, victim, i == sting_times.size() - 1)
	return await _wait(e, e.get_animation_length("sting") - t)

## Gây đòn thẳng lên con mồi: sau cú chụp nó đang bất tử tạm thời nên vùng đánh không thấy được.
func _sting(e: EnemyCharacter, victim: HurtArea3D, last: bool) -> void:
	var target := victim.owner as Node3D
	var p := DamagePacket.new()
	p.source = e
	p.skill_id = data.id
	p.element = data.element
	p.power = sting_power
	p.hit_position = victim.global_position
	if last and poison_status:
		p.apply_statuses = [poison_status]
	var from_left := e.global_position.x <= target.global_position.x
	var stab := Vfx.spawn_once(world(), vfx_frames, &"tail_stab", target.global_position + Vector3.UP * 0.9,
		vfx_pixel_size, Vector2(-8 if from_left else 8, 14))
	stab.flip_h = not from_left
	Vfx.draw_on_top(stab)
	if last:
		Vfx.draw_on_top(Vfx.spawn_once(world(), vfx_frames, &"venom_splash",
			target.global_position + Vector3.UP * 0.05, vfx_pixel_size, Vector2(0, 10)))
	victim.receive_hit(p)
