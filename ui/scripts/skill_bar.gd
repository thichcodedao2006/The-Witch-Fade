## Thanh kỹ năng HUD: ngọc nguyên tố (đòn nền, chuột trái) + 4 ô (phím 1–3, ô 4 = tuyệt kỹ).
## HUD gọi bind(caster); từng ô tự đọc tiếp từ SkillCaster.
extends Control
class_name TWFSkillBar

@onready var orb: TWFElementOrb = $Orb
@onready var slots: Array = [$Slot1, $Slot2, $Slot3, $Slot4]

var caster: SkillCaster

func _ready() -> void:
	TWFSettings.add_keybind_listener(refresh)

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
	orb.bind(caster, caster.basic.data if caster.basic else null)
	for i in slots.size():
		slots[i].bind(caster, _equipped_data(i), _slot_action(i))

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
	slots[index].set_state(state)
func start_cooldown(index: int, seconds: float) -> void:
	slots[index].start_cooldown(seconds)
func set_ult_charge(percent: float) -> void:
	slots[3].set_charge(percent)
