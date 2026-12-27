class_name FoodEffectComponent
extends Node

## Tác dụng của món ăn lên nhân vật: hồi máu / mana dần dần và tăng chỉ số có thời hạn.
## ItemUse gọi eat() sau khi đã trừ món trong túi. Phần đang hồi không lưu vào file save.

@export var health: HealthComponent
@export var mana: ManaComponent
@export var stats: StatsComponent

## Mỗi nhịp hồi cách nhau bao lâu (giây).
const PULSE := 0.5

var _seconds_left := 0.0
var _until_pulse := 0.0
var _health_left := 0.0
var _mana_left := 0.0


func _ready() -> void:
	if health:
		health.died.connect(stop)


func _physics_process(delta: float) -> void:
	if _seconds_left <= 0.0:
		return
	_seconds_left -= delta
	_until_pulse -= delta
	if _until_pulse > 0.0 and _seconds_left > 0.0:
		return
	# Chia phần còn lại cho số nhịp còn lại, nhịp cuối lấy hết nên luôn đủ tổng
	var pulses := maxi(1, roundi(maxf(_seconds_left, 0.0) / PULSE) + 1)
	_until_pulse += PULSE
	var heal := _health_left / pulses
	var restore := _mana_left / pulses
	_health_left -= heal
	_mana_left -= restore
	if health and heal > 0.0:
		health.heal(heal)
	if mana and restore > 0.0:
		mana.restore(restore)
	if _seconds_left <= 0.0:
		stop()


func eat(data: ConsumableData) -> void:
	if data == null:
		return
	if data.over_seconds > 0.0:
		_seconds_left = data.over_seconds
		_until_pulse = PULSE
		_health_left = data.heal_health
		_mana_left = data.restore_mana
	if stats and data.buff_percent != 0.0 and data.buff_seconds > 0.0:
		stats.add_modifier(data.buff_stat, Constants.ModifierOp.PERCENT_ADD, data.buff_percent, _source(data), data.buff_seconds)


func is_healing() -> bool:
	return _seconds_left > 0.0


func has_buff(data: ConsumableData) -> bool:
	return stats != null and data != null and stats.has_source(_source(data))


func stop() -> void:
	_seconds_left = 0.0
	_health_left = 0.0
	_mana_left = 0.0


func _source(data: ConsumableData) -> StringName:
	return StringName("food." + String(data.id))
