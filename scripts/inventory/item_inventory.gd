extends Node
class_name ItemInventory

## Vật phẩm và tiền của người chơi. Lưu JSON qua SaveManager (group saveable).
## Mọi thay đổi đều phát qua EventBus để QuestManager theo dõi được mà
## không cần giữ tham chiếu tới Player.

signal item_changed(data: ItemData, total: int, delta: int)
signal gold_changed(total: int, delta: int)
signal new_items_changed(has_new: bool)

@export var starting_items: Dictionary[StringName, int] = {}
@export var starting_gold: int =0

var _items: Dictionary = {}
var _new_items: Dictionary = {}          # String(id) -> true
var _initializing := false
var gold: int =0



func _ready() -> void:
	add_to_group(Constants.Groups.SAVEABLE)
	gold = starting_gold
	_initializing = true
	for id in starting_items:
		add(id, starting_items[id])
	_initializing = false

## Tìm túi đồ của người chơi từ bất kỳ đâu (pickup, DialogManager, QuestManager).
static func of_player(tree: SceneTree) -> ItemInventory:
	var player := tree.get_first_node_in_group(Constants.Groups.PLAYER)
	return player.get_node_or_null("ItemInventory") as ItemInventory if player else null


# ---------- Vật phẩm ----------

## Mọi nguồn (nhặt, rương, quái rơi, phần thưởng quest) đều gọi hàm này.
## Trả về số lượng thực sự được thêm.
func add(id: StringName, count := 1) -> int:
	if count <= 0:
		return 0
	var data := ItemDB.get_item(id)
	if data == null:
		push_warning("ItemInventory: không có vật phẩm " + id)
		return 0
	var prev: int = amount(id)
	var total: int = prev + count
	_items[String(id)] = total
	if prev == 0 and not _initializing:
		_new_items[String(id)] = true
		new_items_changed.emit(true)
	item_changed.emit(data, total, count)
	EventBus.item_changed.emit(self, id, total, count)
	return count

## Trả về true nếu bớt được đủ số lượng. Thiếu thì không bớt gì cả.
func remove(id: StringName, count := 1) -> bool:
	if count <= 0 or not has(id, count):
		return false
	var total: int = amount(id) - count
	if total > 0:
		_items[String(id)] = total
	else:
		_items.erase(String(id))
		if _new_items.erase(String(id)):
			new_items_changed.emit(has_new_items())
	var data := ItemDB.get_item(id)
	item_changed.emit(data, total, -count)
	EventBus.item_changed.emit(self, id, total, -count)
	return true

func is_new(id: StringName) -> bool:
	return _new_items.has(String(id))

func has_new_items() -> bool:
	return not _new_items.is_empty()

func mark_seen(id: StringName) -> void:
	if _new_items.erase(String(id)):
		new_items_changed.emit(has_new_items())

func mark_all_seen() -> void:
	if _new_items.is_empty():
		return
	_new_items.clear()
	new_items_changed.emit(false)

func amount(id: StringName) -> int:
	return int(_items.get(String(id), 0))

func has(id: StringName, required := 1) -> bool:
	return amount(id) >= required

## Danh sách để vẽ giao diện túi đồ: [{ data: ItemData, count: int }, ...]
func get_entries() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for id in _items:
		var data := ItemDB.get_item(StringName(id))
		if data:
			out.append({ "data": data, "count": int(_items[id]) })
	return out

# ---------- Tiền ----------

func add_gold(amount: int) -> void:
	if amount == 0:
		return
	gold = maxi(0, gold + amount)
	gold_changed.emit(gold, amount)
	EventBus.gold_changed.emit(self, gold, amount)

func can_afford(amount: int) -> bool:
	return gold >= amount

func spend_gold(amount: int) -> bool:
	if not can_afford(amount):
		return false
	add_gold(-amount)
	return true

# ---------- Lưu game ----------

func get_save_key() -> String:
	return "player_items"

func get_save_data() -> Dictionary:
	return { "items": _items.duplicate(), "gold": gold, "new_items": _new_items.keys() }

func load_save_data(saved: Dictionary) -> void:
	_items.clear()
	_new_items.clear()
	var items: Dictionary = saved.get("items", {})
	for id in items:
		_items[String(id)] = int(items[id])
	for id in saved.get("new_items", []):
		var k := String(id)
		if _items.has(k):
			_new_items[k] = true
	gold = int(saved.get("gold", 0))
	gold_changed.emit(gold, 0)
	EventBus.gold_changed.emit(self, gold, 0)
	new_items_changed.emit(has_new_items())
