# res://components/skill_inventory.gd
class_name SkillInventory
extends Node

signal skill_added(data: SkillData, source: StringName)
signal skill_level_changed(data: SkillData, level: int)

## Skill có sẵn khi bắt đầu game (Tàn Lửa, Phóng Hỏa).
@export var starting_skills: Array[SkillData] = []

var _owned: Dictionary = {}        # id (String) -> cấp (int)

func _ready() -> void:
	add_to_group(Constants.Groups.SAVEABLE)
	for s in starting_skills:
		add_skill(s.id, &"start")

# ---------- Nhận và nâng cấp ----------

## Mọi nguồn (rương, boss, cây kỹ năng, quest, farm) đều gọi hàm này.
## Trả về false nếu đã có skill này hoặc ID không tồn tại.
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

## Nâng lên cấp kế tiếp. Trả về false nếu chưa có hoặc đã tối đa.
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

# ---------- Truy vấn ----------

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

func get_owned_normal() -> Array[SkillData]:
	return get_owned().filter(func(s: SkillData): return not s.is_ultimate())

func get_owned_ultimate() -> Array[SkillData]:
	return get_owned().filter(func(s: SkillData): return s.is_ultimate())

# ---------- Lưu game ----------

func get_save_key() -> String:
	return "player_skills"

func get_save_data() -> Dictionary:
	return _owned.duplicate()

func load_save_data(data: Dictionary) -> void:
	_owned.clear()
	for id in data:
		_owned[String(id)] = int(data[id])
