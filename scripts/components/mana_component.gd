class_name ManaComponent
extends Node3D

signal mana_changed(current: float, max_value: float)

@export var max_mana: float = 100.0:
	set = set_max_mana
@export var regen_per_second: float = 4.0   # mốc cấp 1 theo tài liệu skill

var current: float
var regen_enabled := true

func _ready() -> void:
	current = max_mana

func _physics_process(delta: float) -> void:
	if not regen_enabled or current >= max_mana:
		return
	current = minf(current + regen_per_second * delta, max_mana)
	mana_changed.emit(current, max_mana)

func has_mana(cost: float) -> bool:
	return current >= cost

## Trừ Mana nếu đủ. Trả về false và không trừ gì nếu thiếu.
func spend(cost: float) -> bool:
	if cost <= 0.0:
		return true
	if current < cost:
		return false
	current -= cost
	mana_changed.emit(current, max_mana)
	return true

func restore(amount: float) -> void:
	if amount <= 0.0:
		return
	current = minf(current + amount, max_mana)
	mana_changed.emit(current, max_mana)

func set_max_mana(value: float) -> void:
	max_mana = maxf(value, 0.0)
	if is_inside_tree():
		current = minf(current, max_mana)
		mana_changed.emit(current, max_mana)

func get_ratio() -> float:
	return current / max_mana if max_mana > 0.0 else 0.0
