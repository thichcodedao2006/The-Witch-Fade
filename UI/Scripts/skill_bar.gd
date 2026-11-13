## Thanh kỹ năng: 1 đánh thường + 3 kỹ năng (phím 1–3) + tuyệt kỹ (R) + né (Space).
extends Control
class_name TWFSkillBar

@onready var skills: Array = [$Plate/Row/Skill1, $Plate/Row/Skill2, $Plate/Row/Skill3]
@onready var ult: TWFUltSlot = $Plate/Row/Ult

## index 0–2
func set_skill_state(index: int, state: TWFSkillSlot.State) -> void:
	skills[index].set_state(state)

func start_cooldown(index: int, seconds: float) -> void:
	skills[index].start_cooldown(seconds)

func set_ult_charge(percent: float) -> void:
	ult.set_charge(percent)
