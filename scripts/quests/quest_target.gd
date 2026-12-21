class_name QuestTarget
extends Marker3D

## Điểm cần làm của nhiệm vụ — hiện CHẤM ĐỎ có hào quang trên minimap / bản đồ lớn,
## chỉ khi nhiệm vụ này đang được THEO DÕI.
## Đặt trong level tại nơi người chơi cần tới; đặt làm con của vật cần tương tác
## (bụi thảo dược, thân cây, tổ ong, NPC…) thì dấu đi theo vật đó.
##
## Quy tắc hiện (dùng chung với QuestIndicator):
##  - Quest hiện ĐỦ mục tiêu (sequential = false): mọi mục tiêu chưa xong đều có chấm.
##  - Quest TỪNG BƯỚC (sequential = true): chỉ mục tiêu đang làm có chấm.
##  - Đủ mục tiêu → chấm chuyển sang NPC trả nhiệm vụ (QuestIndicator lo).

## Màu duy nhất của mọi dấu nhiệm vụ trên bản đồ.
const MARKER_COLOR := Color("#FF3B30")
const MARKER_KIND := "quest"

@export var quest_id: StringName = &""
## Chỉ số mục tiêu trong QuestData.objectives.
## -1 = hiện suốt lúc quest đang làm, tắt khi đã đủ mục tiêu (chờ trả).
@export var objective_index := -1
## Chỉ hiện khi đã đủ mục tiêu và đang chờ trả nhiệm vụ (bỏ qua objective_index). Dùng ở cổng sang khu có NPC nhận trả:
## NPC ở scene khác nên QuestIndicator của NPC không chỉ đường được.
@export var show_on_turn_in := false
## Chỉ hiện khi đủ các cờ này.
@export var require_flags: Array[String] = []
## Ẩn khi BẤT KỲ cờ nào bật (vd. pickup_flag của bụi thảo dược, state_flag của thân cây đã phá).
@export var hide_flags: Array[String] = []

func _ready() -> void:
	add_to_group(Constants.Groups.QUEST_TARGET)

func get_minimap_marker() -> Dictionary:
	if not is_tracked(quest_id):
		return {}
	for f in require_flags:
		if not WorldState.is_set(f):
			return {}
	for f in hide_flags:
		if WorldState.is_set(f):
			return {}
	var quest := QuestDB.get_quest(quest_id)
	if show_on_turn_in:
		return marker_at(global_position) if QuestManager.is_ready(quest_id) else {}
	if objective_index < 0:
		if QuestManager.get_current_index(quest) == -1:
			return {}
	elif not is_objective_open(quest, objective_index):
		return {}
	return marker_at(global_position)

# =================== Dùng chung ===================

## Quest này có đang được theo dõi trên HUD không.
static func is_tracked(id: StringName) -> bool:
	if id == &"":
		return false
	var t: QuestData = QuestManager.get_tracked()
	return t != null and t.id == id

## Mục tiêu có đang cần làm (để vẽ chấm) không.
static func is_objective_open(quest: QuestData, index: int) -> bool:
	if quest == null or index < 0 or index >= quest.objectives.size():
		return false
	if quest.objectives[index].is_complete(quest.id, index):
		return false
	if quest.sequential:
		return QuestManager.get_current_index(quest) == index
	return true

static func marker_at(pos: Vector3) -> Dictionary:
	return {"kind": MARKER_KIND, "pos": Vector2(pos.x, pos.z), "color": MARKER_COLOR}
