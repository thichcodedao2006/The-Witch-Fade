class_name FireSpinSkill
extends SkillInstance

## HOA-03 Lốc Lửa: giữ phím → vòng ngắm tại con trỏ; thả → đặt lốc.
## Nhấn lại khi lốc còn → siết lốc, nổ sớm (không tốn mana).
## Lúc siết: người chơi dang tay rồi khép lại (recast_anim), quay mặt về phía lốc.
## Khung khép tay (impact_frame 4 = 0,25 s) nên trùng squeeze_time của fire_spin.tscn.

@export var spin_scene: PackedScene
## Animation khi bấm lại để siết lốc. Để trống: không chạy animation.
@export var recast_anim: StringName = &"spin_close"

var _spin: FireSpin

func _execute(level: int, dir: Vector3, target: Vector3) -> void:
	if is_instance_valid(_spin):
		_spin.collapse(false)
	_spin = spawn_entity(spin_scene, target, level, dir) as FireSpin

func on_recast_pressed() -> bool:
	if is_instance_valid(_spin) and not _spin.is_ending():
		_play_recast_anim(_spin.global_position)
		AudioManager.play_at(&"HOA-03_shrink", _spin.global_position)   # siết lốc lửa lại
		_spin.collapse(true)
		return true
	return false

## Animation phủ: vẫn đi được, phím đi không xoay mặt trong lúc diễn.
func _play_recast_anim(spin_pos: Vector3) -> void:
	if recast_anim == &"" or not is_instance_valid(caster):
		return
	var anim := String(recast_anim)
	var length: float = caster.get_animation_length(anim)
	if length <= 0.0:
		return
	caster.change_direction(BaseCharacter.direction_to(caster.global_position, spin_pos))
	caster.play_overlay_animation(anim, length)
