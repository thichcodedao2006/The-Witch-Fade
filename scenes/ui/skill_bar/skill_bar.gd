# res://assets/ui/hud/skill_bar/skill_bar.gd
class_name SkillBar
extends Control

## Thanh skill trong HUD: dựng ô theo SkillCaster.get_bar_entries() (đòn nền, rồi 4 ô).
## HUD gọi bind(caster). Tự vẽ lại khi đổi skill (loadout_changed).
## Chỉ đọc qua API công khai của SkillCaster.

@export var slot_scene: PackedScene = preload("res://scenes/ui/skill_bar/skill_slot.tscn")
## Khoảng trống trước ô tối thượng.
@export var ultimate_gap := 6.0

@onready var _row: HBoxContainer = $Row

var caster: SkillCaster

func bind(p_caster: SkillCaster) -> void:
	if caster and caster.loadout_changed.is_connected(build):
		caster.loadout_changed.disconnect(build)
	caster = p_caster
	if caster:
		caster.loadout_changed.connect(build)
	build()

## Dựng lại các ô.
func build() -> void:
	for c in _row.get_children():
		_row.remove_child(c)
		c.queue_free()
	if caster == null:
		return

	var entries := caster.get_bar_entries()
	for i in entries.size():
		var inst: SkillInstance = entries[i]
		var data: SkillData = inst.get_skill_data() if inst else null
		var action: StringName = _action_for(i)
		var is_ultimate := data != null and data.is_ultimate()
		if is_ultimate:
			_add_gap()
		_add_slot(data, action, is_ultimate)

## Ô 0 là đòn nền, ô 1..4 là các ô skill.
func _action_for(index: int) -> StringName:
	if index == 0:
		return caster.basic_action
	var slot := index - 1
	return caster.slot_actions[slot] if slot < caster.slot_actions.size() else &""

func _add_gap() -> void:
	var gap := Control.new()
	gap.custom_minimum_size.x = ultimate_gap
	gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_row.add_child(gap)

func _add_slot(data: SkillData, action: StringName, is_ultimate: bool) -> void:
	var slot: SkillSlot = slot_scene.instantiate()
	_row.add_child(slot)
	slot.setup(caster, data, action, is_ultimate)
