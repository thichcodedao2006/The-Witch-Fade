class_name ScorpionClawSkill
extends EnemyMeleeSkill

## SCORP-01 · Kẹp: quặp càng phải rồi càng trái theo hướng đã khóa, mỗi càng một vùng đánh.
## Gồng (EnemyAttack.windup) chạy ở anim idle; anim đòn do skill tự phát để khớp khung trúng.
## EnemyAttack: recover >= độ dài anim "claw" (0,57 s).

@export var attack_anim := "claw"
## Giây tính từ đầu anim tới từng khung trúng (khung 3 và 5 ở 14 fps).
@export var hit_times: Array[float] = [0.214, 0.357]

func _execute(level: int, dir: Vector3, _target: Vector3) -> void:
	var e := caster as EnemyCharacter
	var flat := Vector3(dir.x, 0.0, dir.z).normalized()
	_play(e, attack_anim)
	var t := 0.0
	for hit_time in hit_times:
		if not await _wait(e, hit_time - t):
			return
		t = hit_time
		_strike(e, level, flat)
	if await _wait(e, e.get_animation_length(attack_anim) - t):
		e.play_anim(e.anim_idle)

## Một lần khép càng: vùng đánh + hai lưỡi thép khép lại trước mặt.
func _strike(e: EnemyCharacter, level: int, flat: Vector3) -> SkillEntity:
	var pos := e.global_position + flat * reach + Vector3.UP * hit_height
	if vfx_frames and vfx_anim != &"":
		# Điểm khép nằm lệch phải 16 px so với tâm khung
		var s := Vfx.spawn_once(world(), vfx_frames, vfx_anim, pos, vfx_pixel_size, Vector2(-16, 0), false)
		s.no_depth_test = true
		s.render_priority = 1
		Vfx.orient_to_screen(s, flat)
	return spawn_entity(hit_scene, pos, level, flat)

func _play(e: EnemyCharacter, anim: String) -> void:
	e.play_anim(anim)
	e.replay_animation()

## Chờ seconds giây vật lý. false: đòn bị cắt (khựng, choáng, chết).
func _wait(e: EnemyCharacter, seconds: float) -> bool:
	var t := 0.0
	while t < seconds:
		await get_tree().physics_frame
		if not is_instance_valid(e) or e.health.is_dead or e.is_stunned() \
				or e.fsm.current_state != e.fsm.states.get("attack"):
			return false
		t += get_physics_process_delta_time()
	return true
