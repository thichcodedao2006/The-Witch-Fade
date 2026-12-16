class_name WolfPounceSkill
extends WolfBiteSkill

## WOLF-01 · Vồ của Sói rừng: từ tầm trung lao thẳng tới (anim run + bụi chân), tới sát mục tiêu thì
## cắn một cú mạnh hơn. Dùng sau khi nhảy lùi để "lao vào lần nữa".
## Hướng lao KHÓA lúc bắt đầu (người chơi né sang bên được). Dừng sớm khi đụng tường / mép vực.
## EnemyAttack: windup = khựng lấy đà (anim idle), recover >= max thời gian lao + bite_interval.

@export_group("Vồ")
@export var pounce_speed := 12.0
@export var pounce_max_distance := 7.5
## Cắn khi còn cách mục tiêu chừng này mét.
@export var bite_at := 1.4
@export var pounce_anim := "run"
@export var launch_dust_scale := 1.6

func _execute(level: int, dir: Vector3, _target: Vector3) -> void:
	var wolf := caster as Wolf
	if wolf == null:
		return
	var flat := Vector3(dir.x, 0.0, dir.z).normalized()
	if flat == Vector3.ZERO:
		flat = wolf.forward()
	wolf.play_anim(pounce_anim)
	wolf.spawn_dust(flat, launch_dust_scale)
	wolf.begin_drive(flat * pounce_speed)
	var travelled := 0.0
	var prev := wolf.global_position
	while travelled < pounce_max_distance:
		if wolf.has_valid_target() and wolf.distance_to_target() <= bite_at:
			break
		if wolf.is_path_blocked() and travelled > 0.2:
			break
		if not await _wait(wolf, 0.0001):
			return
		var step := wolf.global_position - prev
		step.y = 0.0
		prev = wolf.global_position
		travelled += step.length()
	wolf.end_drive()
	wolf.play_anim(bite_anim)
	wolf.replay_animation()
	_bite(wolf, level, flat)
