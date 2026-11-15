extends Node

## Thư viện nhiệm vụ: id → QuestData. Mọi nơi cần QuestData đều lấy qua đây.

const QUEST_DIR := "res://resources/quests"

var _quests: Dictionary = {}

func _ready() -> void:
	_scan(QUEST_DIR)

func get_quest(id: StringName) -> QuestData:
	return _quests.get(id)

func has_quest(id: StringName) -> bool:
	return _quests.has(id)

func get_all() -> Array[QuestData]:
	var out: Array[QuestData] = []
	out.assign(_quests.values())
	return out

func get_by_type(type: QuestData.Type) -> Array[QuestData]:
	return get_all().filter(func(q: QuestData): return q.type == type)

func _scan(path: String) -> void:
	var dir := DirAccess.open(path)
	if dir == null:
		push_error("QuestDB: không mở được thư mục " + path)
		return
	for file in dir.get_files():
		file = file.trim_suffix(".remap")
		if not file.ends_with(".tres"):
			continue
		var quest := load(path.path_join(file)) as QuestData
		if quest and quest.id != &"":
			if _quests.has(quest.id):
				push_warning("QuestDB: trùng id " + quest.id)
			_quests[quest.id] = quest
	for sub in dir.get_directories():
		_scan(path.path_join(sub))
