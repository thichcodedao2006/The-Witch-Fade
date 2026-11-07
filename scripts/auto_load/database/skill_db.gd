# res://core/skill_db.gd  → Autoload "SkillDB"
extends Node

## Thư viện skill của game: id → SkillData. Mọi nơi cần SkillData đều lấy qua đây.

## Skill người chơi + đòn đánh của quái (đều là SkillData).
const SKILL_DIRS: Array[String] = ["res://resources/skills", "res://resources/enemy/attack"]

var _skills: Dictionary = {}

func _ready() -> void:
	for d in SKILL_DIRS:
		_scan(d)

func get_skill(id: StringName) -> SkillData:
	return _skills.get(id)

func has_skill(id: StringName) -> bool:
	return _skills.has(id)

func get_all() -> Array[SkillData]:
	var out: Array[SkillData] = []
	out.assign(_skills.values())
	return out

func get_by_element(element: Constants.Element) -> Array[SkillData]:
	return get_all().filter(func(s: SkillData): return s.element == element)

func _scan(path: String) -> void:
	var dir := DirAccess.open(path)
	if dir == null:
		push_error("SkillDB: không mở được thư mục " + path)
		return
	for file in dir.get_files():
		file = file.trim_suffix(".remap")              # bản export đổi đuôi .tres thành .remap
		if not file.ends_with(".tres"):
			continue
		var skill := load(path.path_join(file)) as SkillData
		if skill and skill.id != &"":
			if _skills.has(skill.id):
				push_warning("SkillDB: trùng id " + skill.id)
			_skills[skill.id] = skill
	for sub in dir.get_directories():
		_scan(path.path_join(sub))
