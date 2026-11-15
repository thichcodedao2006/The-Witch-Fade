class_name KillObjective
extends QuestObjective

## Hạ đủ số quái. Đếm bằng counter toàn cục "kill.<enemy_id>" mà QuestManager
## tăng ở MỌI cái chết, kể cả khi người chơi chưa nhận nhiệm vụ.

@export var enemy_id: StringName = &""
@export var required_count := 1
## Tính cả số đã hạ TRƯỚC khi nhận nhiệm vụ.
@export var count_retroactive := false

func get_required() -> int:
	return required_count

func get_progress(quest_id: StringName, index: int) -> int:
	var total := _total_kills()
	if count_retroactive:
		return total
	return maxi(0, total - int(WorldState.get_flag(_base_flag(quest_id, index), 0)))

func on_started(quest_id: StringName, index: int) -> void:
	if not count_retroactive:
		WorldState.set_flag(_base_flag(quest_id, index), _total_kills())

func _total_kills() -> int:
	return int(WorldState.get_flag(QuestManager.kill_counter(enemy_id), 0))

func _base_flag(quest_id: StringName, index: int) -> String:
	return get_own_flag(quest_id, index) + ".base"
