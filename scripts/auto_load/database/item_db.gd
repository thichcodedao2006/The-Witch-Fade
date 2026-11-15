extends Node

const ITEM_DIR = "res://resources/items"

var _items: Dictionary ={}

func _ready() -> void:
	_scan(ITEM_DIR)

func get_item(id: StringName) -> ItemData:
	return _items.get(id)

func has_item(id: StringName) -> bool:
	return _items.has(id)

func get_all() -> Array[ItemData]:
	var out: Array[ItemData] = []
	out.assign(_items.values())
	return out

func get_by_category(category: ItemData.Category) -> Array[ItemData]:
	return get_all().filter(func(i: ItemData): return i.category == category)

func _scan(path: String) -> void:
	var dir := DirAccess.open(path)
	if dir == null:
		push_error("ItemDB: không mở được thư mục " + path)
		return
	for file in dir.get_files():
		file = file.trim_suffix(".remap")              # bản export đổi đuôi .tres thành .remap
		if not file.ends_with(".tres"):
			continue
		var item := load(path.path_join(file)) as ItemData
		if item and item.id != &"":
			if _items.has(item.id):
				push_warning("ItemDB: trùng id " + item.id)
			_items[item.id] = item
	for sub in dir.get_directories():
		_scan(path.path_join(sub))
	
