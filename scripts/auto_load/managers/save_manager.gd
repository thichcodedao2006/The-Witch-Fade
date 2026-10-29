extends Node

const SAVE_VERSION := 1
const SAVE_PATH := "user://save_%d.json"

func save_game(slot: int = 0) -> bool:
	var data := {
		"version": SAVE_VERSION,
		"area": GameManager.current_area_path,
		"spawn": GameManager.current_spawn_id,
		"world_state": WorldState.to_dict(),
		"nodes": {},
	}
	for node in get_tree().get_nodes_in_group("saveable"):
		data.nodes[node.get_save_key()] = node.get_save_data()

	var file := FileAccess.open(SAVE_PATH % slot, FileAccess.WRITE)
	if file == null:
		push_error("Không ghi được file save: %s" % FileAccess.get_open_error())
		return false
	file.store_string(JSON.stringify(data, "\t"))
	return true

func load_game(slot: int = 0) -> bool:
	var path := SAVE_PATH % slot
	if not FileAccess.file_exists(path):
		return false
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if typeof(parsed) != TYPE_DICTIONARY:
		push_error("File save bị lỗi: " + path)
		return false
	var data: Dictionary = parsed

	WorldState.from_dict(data.get("world_state", {}))
	await GameManager.change_area(data.get("area", ""), data.get("spawn", "Default"))

	var nodes: Dictionary = data.get("nodes", {})
	for node in get_tree().get_nodes_in_group("saveable"):
		var key: String = node.get_save_key()
		if nodes.has(key):
			node.load_save_data(nodes[key])
	return true

func has_save(slot: int = 0) -> bool:
	return FileAccess.file_exists(SAVE_PATH % slot)
