## Thanh kỹ năng: 1 đánh thường + 3 kỹ năng (phím 1–3) + tuyệt kỹ (4).
## HUD gọi bind(caster); từng ô tự đọc tiếp từ SkillCaster.
extends Control
class_name TWFSkillBar

@onready var basic: TWFSkillSlot = $Plate/Row/Basic
@onready var skills: Array = [$Plate/Row/Skill1, $Plate/Row/Skill2, $Plate/Row/Skill3]
@onready var ult: TWFUltSlot = $Plate/Row/Ult

var caster: SkillCaster

## Nối thanh skill với SkillCaster của Player. Gọi lại khi Player được tạo mới.
func bind(p_caster: SkillCaster) -> void:
	if caster and caster.loadout_changed.is_connected(refresh):
		caster.loadout_changed.disconnect(refresh)
	caster = p_caster
	if caster:
		caster.loadout_changed.connect(refresh)
	refresh()

## Gán lại icon / phím / chi phí mana cho từng ô theo loadout hiện tại.
func refresh() -> void:
	if caster == null:
		return
	basic.bind(caster, caster.basic.data if caster.basic else null, caster.basic_action)
	for i in skills.size():
		skills[i].bind(caster, _equipped_data(i), _slot_action(i))
	ult.bind(caster, _equipped_data(3), _slot_action(3))

func _equipped_data(index: int) -> SkillData:
	if caster == null or index >= caster.equipped.size():
		return null
	var inst: SkillInstance = caster.equipped[index]
	return inst.data if inst else null

func _slot_action(index: int) -> StringName:
	if caster == null or index >= caster.slot_actions.size():
		return &""
	return caster.slot_actions[index]

# ---- API cũ, giữ lại cho chỗ nào đang gọi tay ----
func set_skill_state(index: int, state: TWFSkillSlot.State) -> void:
	skills[index].set_state(state)
func start_cooldown(index: int, seconds: float) -> void:
	skills[index].start_cooldown(seconds)
func set_ult_charge(percent: float) -> void:
	ult.set_charge(percent)
