class_name FishingPool
extends Resource

## Bảng tỉ lệ cá dùng chung cho các điểm câu (có thể gán riêng từng hồ nếu cần).

@export var entries: Array[FishEntry] = []


func roll_fish() -> FishEntry:
	if entries.is_empty():
		return null
	var total_weight := 0.0
	for e in entries:
		if e != null and e.weight > 0.0:
			total_weight += e.weight
	if total_weight <= 0.0:
		return entries[0]

	var r := randf() * total_weight
	var acc := 0.0
	for e in entries:
		if e == null or e.weight <= 0.0:
			continue
		acc += e.weight
		if r <= acc:
			return e
	return entries[entries.size() - 1]
