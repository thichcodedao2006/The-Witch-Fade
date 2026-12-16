extends Node

## Lưu / tải game. Nguồn dữ liệu:
##   - WorldState: cờ quest, cấp / XP / điểm kỹ năng, cây kỹ năng, cutscene, vùng, checkpoint…
##   - Node trong group "saveable": túi đồ, skill đã có, trang bị.
##   - player: máu hiện tại + 4 ô skill. Mana / stamina không lưu (chơi tiếp là đầy).
## Tải game: vào thẳng điểm hồi sinh (checkpoint, chưa có thì chỗ được đưa tới gần nhất).
## Lưu ý: JSON đổi số nguyên thành số thực → luôn int(...) khi đọc counter.

const SAVE_VERSION := 2
const SAVE_PATH := "user://save_%d.json"
## Khu vực mở đầu cho "Game mới".
const FIRST_AREA := "res://levels/level1/wood.tscn"

func save_game(slot: int = 0) -> bool:
	if GameManager.is_changing_area():
		return false                     # đang chuyển khu: trạng thái chưa ổn định
	var data := {
		"version": SAVE_VERSION,
		"saved_at": Time.get_datetime_string_from_system(),
		"area": GameManager.current_area_path,
		"world_state": WorldState.to_dict(),
		"player": GameManager.get_player_save_data(),
		"nodes": {},
	}
	for node in get_tree().get_nodes_in_group(Constants.Groups.SAVEABLE):
		data.nodes[node.get_save_key()] = node.get_save_data()

	var file := FileAccess.open(SAVE_PATH % slot, FileAccess.WRITE)
	if file == null:
		push_error("Không ghi được file save: %s" % FileAccess.get_open_error())
		return false
	file.store_string(JSON.stringify(data, "\t"))
	return true

func load_game(slot: int = 0) -> bool:
	var path := SAVE_PATH % slot
	if not FileAccess.file_exists(path) or GameManager.is_changing_area():
		return false
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if typeof(parsed) != TYPE_DICTIONARY:
		push_error("File save bị lỗi: " + path)
		return false
	var data: Dictionary = parsed

	WorldState.from_dict(data.get("world_state", {}))

	var t := GameManager.get_respawn_target()
	var area: String = t.area if String(t.area) != "" else String(data.get("area", ""))
	var options: Dictionary = t.options
	options["fresh_player"] = true       # không mang đồ / máu của Player đang đứng sang
	options["loading_screen"] = true     # màn hình loading có thanh tiến độ trong lúc nạp map
	await GameManager.change_area(area, t.spawn, options)

	var nodes: Dictionary = data.get("nodes", {})
	for node in get_tree().get_nodes_in_group(Constants.Groups.SAVEABLE):
		var key: String = node.get_save_key()
		if nodes.has(key):
			node.load_save_data(nodes[key])
	GameManager.apply_player_save_data(data.get("player", {}))
	return true

## Xóa tiến trình trong bộ nhớ rồi vào khu mở đầu (không đụng tới file save).
func new_game() -> void:
	WorldState.reset()
	await GameManager.change_area(FIRST_AREA, "Default", { "fresh_player": true })

func has_save(slot: int = 0) -> bool:
	return FileAccess.file_exists(SAVE_PATH % slot)

## Có file save và đọc được (JSON hợp lệ). Main Menu dùng để bật nút "Chơi tiếp".
func is_save_valid(slot: int = 0) -> bool:
	if not has_save(slot):
		return false
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(SAVE_PATH % slot))
	return typeof(parsed) == TYPE_DICTIONARY and (parsed as Dictionary).has("world_state")
