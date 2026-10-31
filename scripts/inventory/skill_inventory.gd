# res://components/skill_inventory.gd
class_name SkillInventory
extends Node

## Skill người chơi đã có và cấp hiện tại. Lưu JSON qua SaveManager (group saveable).

signal skill_added(data: SkillData, source: StringName)
signal skill_level_changed(data: SkillData, level: int)

## Skill có sẵn khi bắt đầu game.
@export var starting_skills: Array[StringName] = []

var _owned: Dictionary = {}        # id (String) -> cấp (int)

func _ready() -> void:
	add_to_group(Constants.Groups.SAVEABLE)
	for id in starting_skills:
		add_skill(id, &"start")

## Mọi nguồn (rương, boss, cây kỹ năng, quest) đều gọi hàm này.
func add_skill(id: StringName, source: StringName = &"") -> bool:
	if has_skill(id):
		return false
	var data := SkillDB.get_skill(id)
	if data == null:
		push_warning("SkillInventory: không có skill " + id)
		return false
	_owned[String(id)] = data.min_level
	skill_added.emit(data, source)
	return true

func upgrade(id: StringName) -> bool:
	if not has_skill(id):
		return false
	var data := SkillDB.get_skill(id)
	var level := get_level(id)
	if level >= data.max_level:
		return false
	_owned[String(id)] = level + 1
	skill_level_changed.emit(data, level + 1)
	return true

func has_skill(id: StringName) -> bool:
	return _owned.has(String(id))

## Cấp hiện tại, 0 nếu chưa sở hữu.
func get_level(id: StringName) -> int:
	return int(_owned.get(String(id), 0))

func get_owned() -> Array[SkillData]:
	var out: Array[SkillData] = []
	for id in _owned:
		var s := SkillDB.get_skill(StringName(id))
		if s:
			out.append(s)
	return out

# ---------- Lưu game ----------

func get_save_key() -> String:
	return "player_skills"

func get_save_data() -> Dictionary:
	return _owned.duplicate()

func load_save_data(saved: Dictionary) -> void:
	_owned.clear()
	for id in saved:
		_owned[String(id)] = int(saved[id])
