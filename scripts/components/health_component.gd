class_name HealthComponent
extends Node3D

signal health_changed(current: float, max_value: float)
signal damaged(amount: float, source: Node)
signal healed(amount: float)
signal died

@export var max_health: float = 100.0:
	set = set_max_health
## Sàn máu tối thiểu (> 0 sẽ không thể chết, dùng cho kẻ địch cần sống tới cutscene rút lui).
@export var min_health: float = 0.0

var current: float
var is_dead := false

func _ready() -> void:
	current = max_health

## Trả về lượng máu thực sự bị trừ (không vượt quá máu đang có, tôn trọng min_health).
func take_damage(amount: float, source: Node = null) -> float:
	if is_dead or amount <= 0.0:
		return 0.0
	var max_dealt := maxf(current - min_health, 0.0) if min_health > 0.0 else current
	var dealt := minf(amount, max_dealt)
	if dealt <= 0.0:
		return 0.0
	current -= dealt
	damaged.emit(dealt, source)
	health_changed.emit(current, max_health)
	if current <= 0.0 and min_health <= 0.0:
		is_dead = true
		died.emit()
	return dealt

## Trả về lượng máu thực sự được hồi (không vượt quá máu tối đa).
func heal(amount: float) -> float:
	if is_dead or amount <= 0.0:
		return 0.0
	var restored := minf(amount, max_health - current)
	if restored <= 0.0:
		return 0.0
	current += restored
	healed.emit(restored)
	health_changed.emit(current, max_health)
	return restored

## Đổi máu tối đa (lên cấp, trang bị). Giữ nguyên tỉ lệ máu hiện tại.
func set_max_health(value: float) -> void:
	var ratio := current / max_health if max_health > 0.0 and current > 0.0 else 1.0
	max_health = maxf(value, 1.0)
	if is_inside_tree():
		current = max_health * ratio
		health_changed.emit(current, max_health)

func get_ratio() -> float:
	return current / max_health if max_health > 0.0 else 0.0

## Hồi đầy và sống lại (dùng khi hồi sinh ở điểm nghỉ).
func reset() -> void:
	is_dead = false
	current = max_health
	health_changed.emit(current, max_health)
