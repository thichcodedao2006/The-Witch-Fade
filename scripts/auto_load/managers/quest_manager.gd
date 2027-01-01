extends Node

## Điều phối nhiệm vụ. KHÔNG giữ trạng thái: mọi thứ nằm trong WorldState,
## tiến độ luôn được hỏi lại từ WorldState / ItemInventory.
##
## Hệ quả: SaveManager lưu quest miễn phí (đã lưu WorldState.to_dict()),
## và load save không cần đồng bộ cache nào cả.
##
## Quy ước cờ:
##   quest.<id>.active        bool  đang nhận
##   quest.<id>.ready         bool  đủ mục tiêu, chờ NPC trả nhiệm vụ
##   quest.<id>.done          bool  đã trả nhiệm vụ
##   quest.<id>.obj.<n>       bool/int  cờ riêng của mục tiêu
##   quest.<id>.obj.<n>.base  int   mốc counter lúc nhận (KillObjective)
##   kill.<enemy_id>          int   counter toàn cục, tăng cả khi chưa nhận quest

const F_ACTIVE := "quest.%s.active"
const F_READY := "quest.%s.ready"
const F_DONE := "quest.%s.done"
const F_KILL := "kill.%s"
const F_REVEALED := "quest.%s.revealed"
## Mỗi loại một ô theo dõi. String id, "" = đang trống / người chơi bỏ theo dõi.
## Chưa có cờ (save cũ) = quest cùng loại nhận sớm nhất.
const F_TRACKED: Dictionary[QuestData.Type, String] = {
	QuestData.Type.MAIN: "quest.tracked.main",
	QuestData.Type.SIDE: "quest.tracked.side",
}
const F_ORDER := "quest.%s.order"    # int: thứ tự nhận (1, 2, 3…), để chọn quest theo dõi tiếp theo
const F_ORDER_SEQ := "quest.order_seq"

## Nhiệm vụ → npc_id của NPC nhận báo cáo. Dùng cho dòng "Quay về gặp…", lời nhắc của cú và mũi tên chỉ đường.
const REPORT_NPC: Dictionary[StringName, StringName] = {
	&"mq_moc_01": &"old_hag",
	&"mq_moc_02": &"village_chief",
	&"mq_moc_03a": &"village_chief",
	&"mq_moc_03b": &"village_chief",
	&"mq_moc_05": &"village_chief",
	&"mq_moc_06a": &"ritual_keeper",
	&"mq_moc_06c": &"ritual_keeper",
	&"mq_moc_08": &"city_lord",
	&"sq_moc_01": &"trade_chief",
	&"sq_moc_02": &"fisherman",
	&"sq_moc_03": &"craftsman",
	&"sq_moc_04": &"village_scout",
	&"sq_moc_05": &"carpenter",
}

## Chặn đệ quy: mọi thay đổi cờ bên trong vòng duyệt sẽ bật _dirty
## thay vì gọi lại _refresh() lồng nhau.
var _refreshing := false
var _dirty := false
## Các quest đang trong quá trình nhận — chặn _refresh() gọi lồng vào start().
var _starting: Array[StringName] = []

func _ready() -> void:
	EventBus.entity_died.connect(_on_entity_died)
	EventBus.flag_changed.connect(_refresh.unbind(2))
	EventBus.item_changed.connect(_refresh.unbind(4))
	# Sau khi load save hoặc đổi map: WorldState.from_dict không phát signal,
	# nên quét lại một lần để bắt các quest auto_start.
	EventBus.area_change_finished.connect(_refresh.unbind(1))

# =================== Tra cứu ===================

func inventory() -> ItemInventory:
	return ItemInventory.of_player(get_tree())

func kill_counter(enemy_id: StringName) -> String:
	return F_KILL % enemy_id

func is_active(id: StringName) -> bool:
	return WorldState.is_set(F_ACTIVE % id)

func is_done(id: StringName) -> bool:
	return WorldState.is_set(F_DONE % id)

## Đủ mục tiêu, đang chờ người chơi quay về báo cáo.
func is_ready(id: StringName) -> bool:
	return WorldState.is_set(F_READY % id)

func can_start(quest: QuestData) -> bool:
	return quest != null and not is_active(quest.id) and not _starting.has(quest.id) \
		and not is_done(quest.id) and quest.is_available()

func get_active() -> Array[QuestData]:
	return QuestDB.get_all().filter(func(q: QuestData): return is_active(q.id))

## Chỉ số mục tiêu đang làm. -1 = đã xong hết.
func get_current_index(quest: QuestData) -> int:
	for i in quest.objectives.size():
		if not quest.objectives[i].is_complete(quest.id, i):
			return i
	return -1

## NPC cần về báo cáo ngay lúc này. &"" = còn việc phải làm, hoặc nhiệm vụ không cần báo cáo.
## Nhiệm vụ auto_complete có mục tiêu cuối chính là bước báo cáo, nên chỉ xét các mục tiêu trước nó.
func get_report_npc(quest: QuestData) -> StringName:
	if quest == null or not is_active(quest.id):
		return &""
	var work := quest.objectives.size() - (1 if quest.auto_complete else 0)
	for i in work:
		if not quest.objectives[i].is_complete(quest.id, i):
			return &""
	return REPORT_NPC.get(quest.id, &"")

## Các mục tiêu nên vẽ trong nhật ký, theo thứ tự.
func get_visible_indices(quest: QuestData) -> Array[int]:
	var out: Array[int] = []
	var current := get_current_index(quest)
	for i in quest.objectives.size():
		var obj: QuestObjective = quest.objectives[i]
		if obj.always_hidden:
			continue
		if obj.hidden_until_reached and current >= 0 and i > current:
			continue
		if quest.sequential and current >= 0 and i > current:
			continue
		out.append(i)
	return out
	
func is_revealed(id: StringName) -> bool:
	return WorldState.is_set(F_REVEALED % id)

## Quest có được vẽ lên HUD không. Quest ẩn vẫn chạy, chỉ là không ai thấy.
func is_shown(quest: QuestData) -> bool:
	return quest != null and (not quest.hidden or is_revealed(quest.id))

## Cho một nhiệm vụ ẩn lộ ra. Gọi từ timeline: quest:reveal:sq_moc_02
func reveal(id: StringName) -> void:
	var quest := QuestDB.get_quest(id)
	if quest == null or is_revealed(id):
		return
	WorldState.set_flag(F_REVEALED % id, true)
	EventBus.quest_progress_changed.emit(quest)      # để HUD vẽ lại
	_auto_track_on_start(quest)                      # vừa lộ ra = vừa nhận

# =================== Điều khiển ===================

func start(id: StringName) -> bool:
	var quest := QuestDB.get_quest(id)
	if not can_start(quest):
		return false
	_starting.append(id)
	for i in quest.objectives.size():
		quest.objectives[i].on_started(quest.id, i)
	WorldState.set_flag(F_ORDER % id, WorldState.add_counter(F_ORDER_SEQ))
	WorldState.set_flag(F_ACTIVE % id, true)
	_starting.erase(id)
	EventBus.quest_started.emit(quest)
	_evaluate(quest)        # có thể xong sẵn: nguyên liệu nhặt từ trước
	_auto_track_on_start(quest)
	return true

func complete(id: StringName) -> bool:
	var quest := QuestDB.get_quest(id)
	if quest == null or not is_active(id) or get_current_index(quest) != -1:
		return false

	# Đặt cờ TRƯỚC: mọi _refresh() sinh ra bên dưới sẽ bỏ qua quest này.
	WorldState.set_flag(F_ACTIVE % id, false)
	WorldState.set_flag(F_READY % id, false)
	WorldState.set_flag(F_DONE % id, true)

	for i in quest.objectives.size():
		quest.objectives[i].on_turned_in(quest.id, i)

	var inv := inventory()
	if inv:
		if quest.reward_gold != 0:
			inv.add_gold(quest.reward_gold)
		for item_id in quest.reward_items:
			inv.add(item_id, quest.reward_items[item_id])
	for f in quest.reward_flags:
		WorldState.set_flag(f, true)
	for c in quest.reward_counters:
		WorldState.add_counter(c)
	if quest.reward_xp > 0:
		EventBus.xp_granted.emit(quest.reward_xp, quest)

	_auto_track_on_complete(quest)
	EventBus.quest_completed.emit(quest)
	return true

func set_objective_flag(id: StringName, index: int, value: Variant = true) -> void:
	var quest := QuestDB.get_quest(id)
	if quest == null or index >= quest.objectives.size():
		push_warning("QuestManager: không có mục tiêu %s[%d]" % [id, index])
		return
	WorldState.set_flag(quest.objectives[index].get_own_flag(id, index), value)

# =================== Vòng duyệt ===================

func _evaluate(quest: QuestData) -> void:
	if not is_active(quest.id):
		return
	if quest.hidden and quest.reveal_on_progress and not is_revealed(quest.id) \
			and has_progress(quest):
		reveal(quest.id)
	var finished := get_current_index(quest) == -1
	if quest.id == &"mq_moc_03b" and quest.objectives.size() >= 2:
		var mats_ready := quest.objectives[0].is_complete(quest.id, 0) and quest.objectives[1].is_complete(quest.id, 1)
		if mats_ready != WorldState.is_set("moc.prep.craft_ready"):
			WorldState.set_flag("moc.prep.craft_ready", mats_ready)
	if finished and quest.auto_complete:
		complete(quest.id)
	elif finished or WorldState.is_set(F_READY % quest.id):
		WorldState.set_flag(F_READY % quest.id, finished)
	EventBus.quest_progress_changed.emit(quest)

## Đã chạm vào quest này chưa — bất kỳ mục tiêu nào có tiến độ > 0.
func has_progress(quest: QuestData) -> bool:
	for i in quest.objectives.size():
		if quest.objectives[i].get_progress(quest.id, i) > 0:
			return true
	return false

## Quét lại toàn bộ quest. Rẻ: ~12 quest × vài mục tiêu = vài chục phép so sánh.
## Đổi lại, KHÔNG có đường nào để quên cập nhật tiến độ.
func _refresh() -> void:
	if _refreshing:
		_dirty = true          # thay đổi sinh ra bên trong vòng duyệt
		return
	_refreshing = true
	_dirty = true
	var guard := 0
	while _dirty and guard < 8:  # quest này xong mở quest kia, lặp tới khi ổn định
		_dirty = false
		guard += 1
		for quest in QuestDB.get_all():
			if is_done(quest.id):
				continue
			if is_active(quest.id):
				_evaluate(quest)
			elif quest.auto_start and can_start(quest):
				start(quest.id)
	_refreshing = false

func _on_entity_died(entity: Node, _killer: Node) -> void:
	var enemy := entity as EnemyCharacter
	if enemy == null or enemy.data == null or enemy.data.id == &"":
		return
	WorldState.add_counter(kill_counter(enemy.data.id))
	# Rơi thêm Sáp Ong Cứng khi đang làm MQ-MOC-03B (chống thiếu nguyên liệu)
	if enemy.data.id == &"bee" and is_active(&"mq_moc_03b"):
		var inv := inventory()
		if inv and inv.amount(&"sap_ong_cung") < 4:
			inv.add(&"sap_ong_cung", 1)
	# Ong Tinh Anh luôn thưởng thêm 1 Sáp Ong Cứng khi chưa hoàn thành chuẩn bị (03A/03B)
	if enemy.data.id == &"elite_bee" and not is_done(&"mq_moc_03b"):
		var inv_e := inventory()
		if inv_e:
			inv_e.add(&"sap_ong_cung", 1)
			var wax_data := ItemDB.get_item(&"sap_ong_cung")
			EventBus.toast_requested.emit(
				wax_data.icon if wax_data else null,
				"Nhận Sáp Ong Cứng",
				"Thu từ Ong Tinh Anh (+1)",
				"normal"
			)
	# Hết trận Ong Chúa thì tắt buff kháng Ong Chúa
	if enemy.data.id == &"queen_bee" and WorldState.is_set("moc.buff.queen_resist"):
		WorldState.set_flag("moc.buff.queen_resist", false)
	# add_counter → set_flag → flag_changed → _refresh(). Không gọi tay.

# =================== Theo dõi (HUD) ===================

## Quest loại này đang hiện trên HUD. null nếu ô trống hoặc quest đó không còn hợp lệ.
func get_tracked(type: QuestData.Type) -> QuestData:
	var id: Variant = WorldState.get_flag(F_TRACKED[type])
	if id == null:
		return _pick_fallback(type)
	if str(id) == "":
		return null
	var quest := QuestDB.get_quest(StringName(str(id)))
	if quest == null or not is_active(quest.id) or not is_shown(quest):
		return null
	return quest

## Cho quest này vào ô theo dõi của loại nó, thay quest đang ở đó. Ô của loại kia giữ nguyên.
func track(id: StringName) -> bool:
	var quest := QuestDB.get_quest(id)
	if quest == null or not is_active(id) or not is_shown(quest):
		push_warning("QuestManager: không thể theo dõi '%s'" % id)
		return false
	_set_tracked(quest.type, quest)
	return true

## Bỏ theo dõi: để trống ô của loại này.
func untrack(type: QuestData.Type) -> void:
	_set_tracked(type, null)

func _set_tracked(type: QuestData.Type, quest: QuestData) -> void:
	WorldState.set_flag(F_TRACKED[type], String(quest.id) if quest else "")
	EventBus.quest_tracked_changed.emit()

## Quest cùng loại nhận sớm nhất (F_ORDER). Save cũ chưa có thứ tự → xếp sau, theo id.
func _pick_fallback(type: QuestData.Type) -> QuestData:
	var shown := get_active().filter(func(q: QuestData): return q.type == type and is_shown(q))
	if shown.is_empty():
		return null
	shown.sort_custom(func(a: QuestData, b: QuestData):
		var oa := _order_of(a.id)
		var ob := _order_of(b.id)
		if oa != ob:
			return oa < ob
		return String(a.id) < String(b.id))
	return shown[0]

func _order_of(id: StringName) -> int:
	var v: Variant = WorldState.get_flag(F_ORDER % id, 0)
	var n := int(v) if typeof(v) in [TYPE_INT, TYPE_FLOAT] else 0
	return n if n > 0 else 1 << 30

## Nhận quest → chỉ tự theo dõi khi ô của loại đó đang trống; không giành ô của quest đang theo dõi.
func _auto_track_on_start(quest: QuestData) -> void:
	if not is_active(quest.id) or not is_shown(quest):
		return
	var current := get_tracked(quest.type)
	if current == null or current == quest:
		track(quest.id)

func _auto_track_on_complete(quest: QuestData) -> void:
	var id := String(quest.id)
	if str(WorldState.get_flag(F_TRACKED[quest.type], id)) != id:
		return                                   # không phải quest đang theo dõi
	_set_tracked(quest.type, _pick_fallback(quest.type))
