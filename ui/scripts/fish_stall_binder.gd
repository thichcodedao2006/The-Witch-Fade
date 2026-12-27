class_name FishStallBinder
extends Node

## Cầu nối Gameplay (EventBus.fish_stall_opened, ItemInventory, QuestManager, WorldState) ↔ TWFFishStallUI.
## Nằm trên HUD nên vẫn đếm giờ trống chỗ giá đủ khi người chơi đi xa sạp.

@export var stall_ui: TWFFishStallUI
@export var hud: TWFHud
@export var buyer: FishBuyerData

## Số giây đã chơi kể từ lần trống chỗ gần nhất. Giữ qua các lần đổi map, không ghi vào file lưu.
static var _refill_time := 0.0

var _is_open := false
var _player: PlayerCharacter
var _inventory: ItemInventory


func _ready() -> void:
	stall_ui.sell_requested.connect(_on_sell_requested)
	stall_ui.closed.connect(_close)
	EventBus.fish_stall_opened.connect(_open)


func _process(delta: float) -> void:
	if _is_open or GameManager.state != Constants.GameState.PLAYING:
		return
	if buyer.slots_used() == 0:
		_refill_time = 0.0
		return
	_refill_time += delta
	if _refill_time >= buyer.slot_refill_seconds:
		_refill_time = 0.0
		buyer.free_slot()


func is_open() -> bool:
	return _is_open


func _open() -> void:
	_player = get_tree().get_first_node_in_group(Constants.Groups.PLAYER) as PlayerCharacter
	_inventory = ItemInventory.of_player(get_tree())
	if _is_open or _player == null or _inventory == null:
		return
	_is_open = true
	if hud.book and hud.book.visible:
		hud.book.close()
	if hud.world_map and hud.world_map.visible:
		hud.world_map.close()
	_player.set_controls_enabled(false)
	CutsceneDirector.hold_world(self)
	CutsceneDirector.protect_player(self)
	hud.set_gameplay_hud_hidden(true, 0.2)
	_fade_quest_tracker(0.0)
	stall_ui.open_panel()
	stall_ui.set_data(_view_data())


func _close() -> void:
	if not _is_open:
		return
	_is_open = false
	stall_ui.close_panel()
	hud.set_gameplay_hud_hidden(false, 0.25)
	_fade_quest_tracker(1.0)
	CutsceneDirector.release_world(self)
	CutsceneDirector.unprotect_player(self)
	if is_instance_valid(_player):
		_player.set_controls_enabled(true)
	EventBus.fish_stall_closed.emit()


## Sạp nằm giữa màn hình nên che mất nửa bảng nhiệm vụ: ẩn bảng khi mở, đóng thì hiện lại.
func _fade_quest_tracker(alpha: float) -> void:
	create_tween().tween_property(hud.tracker, "modulate:a", alpha, 0.2)


## orders: { id cá: số con }. Tính lại từ túi thật, không tin số tiền giao diện đang hiện.
func _on_sell_requested(orders: Dictionary) -> void:
	if not _is_open:
		return
	var slots := buyer.slots_left()
	var sold := 0
	var gold := 0
	var names: Array[String] = []
	for e in _entries():
		var count := mini(int(orders.get(e.id, 0)), e.free)
		if count <= 0 or not _inventory.remove(StringName(e.id), count):
			continue
		gold += FishBuyerData.quote(e.price, e.low_price, count, slots)
		slots = maxi(0, slots - count)
		sold += count
		names.append(e.name)
	if sold == 0:
		return
	buyer.use_slots(sold)
	_inventory.add_gold(gold)
	stall_ui.set_data(_view_data())
	stall_ui.show_notice("Đã bán %d %s, nhận %s vàng." % [sold, names[0] if names.size() == 1 else "con cá", TWFUI.fmt_int(gold)])


func _view_data() -> Dictionary:
	return {
		"stall_name": buyer.stall_name,
		"gold": _inventory.gold,
		"slots_left": buyer.slots_left(),
		"slots_max": buyer.full_price_slots,
		"refill_text": "Cứ %s phút chơi, sạp thu mua thêm 1 con giá đủ." % String.num(buyer.slot_refill_seconds / 60.0, 1).trim_suffix(".0"),
		"entries": _entries(),
	}


## Các loài sạp mua, cá đắt đứng trước.
func _entries() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for fish in buyer.pool.entries:
		var item := ItemDB.get_item(fish.item_id)
		if item == null:
			continue
		var have := _inventory.amount(item.id)
		var need := _quest_need(item.id)
		var held := mini(need.count, have)
		out.append({
			"id": String(item.id), "name": item.display_name, "icon": item.icon, "lore": item.description,
			"rarity": fish.rarity, "rarity_name": fish.get_rarity_label(),
			"price": item.value, "low_price": buyer.low_price(item.value),
			"have": have, "held": held, "free": have - held, "quest": need.title,
			"known": have > 0 or WorldState.is_set(FishingSpot.DISCOVERED_FLAG_PREFIX + String(item.id)),
		})
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.price > b.price)
	return out


## Số con mà các nhiệm vụ đang làm sẽ lấy khi trả nhiệm vụ, và tên nhiệm vụ cần nó.
func _quest_need(id: StringName) -> Dictionary:
	var need := {"count": 0, "title": ""}
	for quest in QuestManager.get_active():
		for goal in quest.objectives:
			var collect := goal as CollectObjective
			if collect and collect.item_id == id and collect.consume_on_turn_in:
				need.count += collect.required_count
				need.title = quest.title
	return need
