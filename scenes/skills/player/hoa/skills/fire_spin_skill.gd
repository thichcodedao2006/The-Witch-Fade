class_name FireSpinSkill
extends SkillInstance

## HOA-03 Lốc Lửa: giữ phím → vòng ngắm tại con trỏ; thả → đặt lốc.
## Nhấn lại khi lốc còn → siết lốc, nổ sớm (không tốn mana).

@export var spin_scene: PackedScene

var _spin: FireSpin

func _execute(level: int, dir: Vector3, target: Vector3) -> void:
	if is_instance_valid(_spin):
		_spin.collapse(false)
	_spin = spawn_entity(spin_scene, target, level, dir) as FireSpin

func on_recast_pressed() -> bool:
	if is_instance_valid(_spin) and not _spin.is_ending():
		_spin.collapse(true)
		return true
	return false
