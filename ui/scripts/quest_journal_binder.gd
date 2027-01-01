class_name QuestJournalBinder
extends Node

## Cầu nối QuestManager ↔ TWFQuestJournal. Đổ dữ liệu mỗi lần Nhật ký được mở,
## và chuyển checkbox "Theo dõi" thành QuestManager.track() / untrack().

@export var journal: TWFQuestJournal

func _ready() -> void:
	if journal == null:
		journal = get_parent() as TWFQuestJournal
	assert(journal != null, "QuestJournalBinder: phải là con của QuestJournal hoặc gán 'journal'")
	journal.track_toggled.connect(_on_track_toggled)
	journal.visibility_changed.connect(_refresh_if_open)
	EventBus.quest_tracked_changed.connect(_refresh_if_open)
	_refresh_if_open()

func _refresh_if_open() -> void:
	if journal.is_visible_in_tree():
		journal.set_quests(_build_data())

func _on_track_toggled(quest_id: String, tracked: bool) -> void:
	# Thất bại (quest không còn hợp lệ) thì vẽ lại để nút không kẹt ở trạng thái sai.
	var quest := QuestDB.get_quest(StringName(quest_id))
	if not tracked and quest:
		QuestManager.untrack(quest.type)
	elif not QuestManager.track(StringName(quest_id)):
		_refresh_if_open()

func _build_data() -> Array:
	var out: Array = []
	for quest in QuestDB.get_all():
		var active := QuestManager.is_active(quest.id)
		var done := QuestManager.is_done(quest.id)
		if not QuestManager.is_shown(quest) or (not active and not done):
			continue
		var state_text := "Đang làm"
		var state := "active"
		if done:
			state_text = "Đã xong"
			state = "done"
		elif QuestManager.is_ready(quest.id):
			state_text = "Chờ báo cáo"
			state = "ready"
		out.append({
			"id": String(quest.id),
			"name": quest.title,
			"type": "main" if quest.type == QuestData.Type.MAIN else "side",
			"state": state,
			"state_text": state_text,
			# QuestData chưa có 2 trường này: thêm @export giver_name / location vào QuestData là tự hiện.
			"giver": str(quest.get("giver_name")) if quest.get("giver_name") != null else "",
			"location": str(quest.get("location")) if quest.get("location") != null else "",
			"journal": quest.summary,
			"tracked": quest == QuestManager.get_tracked(quest.type),
			"objectives": _objectives(quest, done),
			"rewards": _rewards(quest),
		})
	# "main" < "side" theo bảng chữ cái → quest chính luôn nằm trên.
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return a.type < b.type if a.type != b.type else a.id < b.id)
	return out

## Nhật ký hiện ĐỦ mục tiêu (kể cả bước chưa tới), không phụ thuộc sequential.
## Ngoại lệ: always_hidden thì bỏ hẳn; hidden_until_reached chưa tới thì hiện "???".
func _objectives(quest: QuestData, done: bool) -> Array:
	var current := -1 if done else QuestManager.get_current_index(quest)
	var rows: Array = []
	for i in quest.objectives.size():
		var obj: QuestObjective = quest.objectives[i]
		if obj.always_hidden:
			continue
		if obj.hidden_until_reached and current >= 0 and i > current:
			rows.append({ "text": "???", "state": "todo", "progress": "" })
			continue
		# Quest đã trả: không đọc tiến độ — CollectObjective đã bị trừ đồ nên sẽ ra 0/3.
		var ok: bool = done or obj.is_complete(quest.id, i)
		var progress := ""
		if obj.shows_counter() and not done:
			progress = "%d/%d" % [obj.get_progress(quest.id, i), obj.get_required()]
		rows.append({ "text": obj.description, "state": "done" if ok else "todo",
			"progress": progress })
	return rows

func _rewards(quest: QuestData) -> Array:
	var out: Array = []
	if quest.reward_gold > 0:
		out.append({ "kind": "gold", "text": "%d vàng" % quest.reward_gold })
	for item_id in quest.reward_items:
		var data := ItemDB.get_item(item_id)
		var item_name := data.display_name if data else String(item_id)
		out.append({ "kind": "item", "text": "%s ×%d" % [item_name, quest.reward_items[item_id]] })
	return out
