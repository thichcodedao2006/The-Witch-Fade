class_name QuestTarget
extends Marker3D

## Điểm đến của nhiệm vụ — hiện chấm trên minimap khi đúng mục tiêu đang làm.
## Đặt trong level tại nơi người chơi cần tới.

@export var quest_id: StringName = &""
## Chỉ số mục tiêu trong QuestData.objectives. -1 = hiện suốt lúc quest đang làm.
@export var objective_index := -1
## Chỉ hiện khi quest này đang được theo dõi trên HUD.
@export var only_when_tracked := true
## target (dấu X đỏ: địa điểm cần làm) | goal (chấm tròn) | new_quest (hình thoi "!")
@export_enum("target", "goal", "new_quest") var kind := "target"

func _ready() -> void:
	add_to_group(Constants.Groups.QUEST_TARGET)

func get_minimap_marker() -> Dictionary:
	if quest_id == &"" or not QuestManager.is_active(quest_id):
		return {}
	var quest := QuestDB.get_quest(quest_id)
	if quest == null or quest.exploration:
		return {}
	if only_when_tracked:
		var tracked := QuestManager.get_tracked()
		if tracked == null or tracked.id != quest_id:
			return {}
	if objective_index >= 0 and QuestManager.get_current_index(quest) != objective_index:
		return {}
	var color := QuestIndicator.TARGET_COLOR if kind == "target" \
		else QuestIndicator.color_for_quest(quest_id)
	return {"kind": kind, "pos": Vector2(global_position.x, global_position.z), "color": color}
