class_name QuestTarget
extends Marker3D

## Điểm cần làm của nhiệm vụ — hiện DẤU "!" có vòng sóng trên minimap / bản đồ lớn,
## chỉ khi nhiệm vụ này đang được THEO DÕI.
## Đặt trong level tại nơi người chơi cần tới; đặt làm con của vật cần tương tác
## (bụi thảo dược, thân cây, tổ ong, NPC…) thì dấu đi theo vật đó.
##
## Quy tắc hiện (dùng chung với QuestIndicator):
##  - Quest hiện ĐỦ mục tiêu (sequential = false): mọi mục tiêu chưa xong đều có dấu.
##  - Quest TỪNG BƯỚC (sequential = true): chỉ mục tiêu đang làm có dấu.
##  - Đủ mục tiêu → dấu chuyển sang NPC trả nhiệm vụ (QuestIndicator lo).

## Màu nhân lên icon dấu nhiệm vụ: trắng = giữ nguyên màu ảnh gốc (vàng).
const MARKER_COLOR := Color.WHITE
## Quest phụ: tím. Ảnh gốc vàng gần như không có xanh dương nên phải nhân kênh này lên > 1.
const SIDE_MARKER_COLOR := Color(0.75, 0.6, 4.0)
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
		return marker_at(global_position, quest.type, QuestManager.get_report_npc(quest)) if QuestManager.is_ready(quest_id) else {}
	if objective_index < 0:
		if QuestManager.get_current_index(quest) == -1:
			return {}
	elif not is_objective_open(quest, objective_index):
		return {}
	return marker_at(global_position, quest.type, QuestManager.get_report_npc(quest))

# =================== Dùng chung ===================

## Quest này có đang được theo dõi trên HUD không.
static func is_tracked(id: StringName) -> bool:
	if id == &"":
		return false
	var quest := QuestDB.get_quest(id)
	return quest != null and QuestManager.get_tracked(quest.type) == quest

## Mục tiêu có đang cần làm (để vẽ dấu) không.
static func is_objective_open(quest: QuestData, index: int) -> bool:
	if quest == null or index < 0 or index >= quest.objectives.size():
		return false
	if quest.objectives[index].is_complete(quest.id, index):
		return false
	if quest.sequential:
		return QuestManager.get_current_index(quest) == index
	return true

## npc_id: NPC đang chờ người chơi tại đây (hoặc sau cổng này) → HudBinder vẽ thêm mũi tên có chân dung.
static func marker_at(pos: Vector3, type: QuestData.Type, npc_id: StringName = &"") -> Dictionary:
	return {"kind": MARKER_KIND, "pos": Vector2(pos.x, pos.z),
		"color": MARKER_COLOR if type == QuestData.Type.MAIN else SIDE_MARKER_COLOR,
		"world": pos, "npc_id": npc_id}
