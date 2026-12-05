class_name CollectObjective
extends QuestObjective

## Có đủ vật phẩm trong túi. Luôn tính ngược vì chỉ đọc số thật trong túi —
## nhặt trước khi nhận nhiệm vụ vẫn được tính.

@export var item_id: StringName = &""
@export var required_count := 1
## Vật phẩm bị lấy đi khi trả nhiệm vụ (nộp nguyên liệu cho NPC).
## Tắt với loại "mang theo để mở đường" như Lễ Vật Mộc.
@export var consume_on_turn_in := true
## Nếu cờ này đã bật (vd. đã giao nguyên liệu cho thợ chế tạo xong), mục tiêu vẫn giữ trạng thái hoàn thành.
@export var satisfied_by_flag := ""

func get_required() -> int:
	return required_count

func get_progress(_quest_id: StringName, _index: int) -> int:
	if satisfied_by_flag != "" and WorldState.is_set(satisfied_by_flag):
		return required_count
	var inv := QuestManager.inventory()
	return inv.amount(item_id) if inv else 0

func on_turned_in(_quest_id: StringName, _index: int) -> void:
	if consume_on_turn_in:
		var inv := QuestManager.inventory()
		if inv:
			inv.remove(item_id, required_count)
