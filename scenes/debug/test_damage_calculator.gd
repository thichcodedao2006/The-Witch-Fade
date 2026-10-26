# res://debug/test_damage_calculator.gd
extends Node

const E := Constants.Element
const S := Constants.Stat
const Op := Constants.ModifierOp

var _pass := 0
var _fail := 0

func _ready() -> void:
	var attacker := _make_unit(0.0)

	print("--- Hệ số nguyên tố (Mục 2.4) ---")
	_check("Tàn Lửa (Hỏa 32) → Kim, khắc", _calc(attacker, 32, E.HOA, E.KIM), 40.0)
	_check("Tàn Lửa (Hỏa 32) → Mộc, trung tính", _calc(attacker, 32, E.HOA, E.MOC), 32.0)
	_check("Rễ Trói (Mộc 40) → Mộc, cùng hệ", _calc(attacker, 40, E.MOC, E.MOC), 36.0)
	_check("Rễ Trói (Mộc 40) → Kim, bị khắc", _calc(attacker, 40, E.MOC, E.KIM), 32.0)

	print("--- Phòng thủ ---")
	_check("Mộc 40 → Thổ, 100 Thủ", _calc(attacker, 40, E.MOC, E.THO, 100.0), 25.0)

	print("--- Modifier ---")
	var buffed := _make_unit(0.0)
	buffed.get_node("StatsComponent").set_base(S.SPELL_DAMAGE, 120.0)
	_check("Sát thương phép 120, Mộc 40 → Hỏa", _calc(buffed, 40, E.MOC, E.HOA), 48.0)

	var burned := _make_unit(0.0)
	burned.get_node("StatsComponent").add_modifier(S.DAMAGE_DEALT, Op.MULTIPLY, 0.9, &"status:burn")
	_check("Người đánh bị Thiêu đốt (×0,9), Hỏa 32 → Mộc", _calc(burned, 32, E.HOA, E.MOC), 28.8)

	_check("Mục tiêu có 3 tầng Gai (+15%), Mộc 40 → Mộc",
		_calc(attacker, 40, E.MOC, E.MOC, 0.0, 0.15), 41.4)

	print("=== Kết quả: %d đúng, %d sai ===" % [_pass, _fail])

## Tạo một "nhân vật giả" chỉ gồm Node + StatsComponent.
func _make_unit(defense: float) -> Node:
	var unit := Node.new()
	var stats := StatsComponent.new()
	stats.name = "StatsComponent"
	stats.base_defense = defense          # gán trước khi vào cây scene để _ready() đọc đúng
	unit.add_child(stats)
	add_child(unit)                       # lúc này _ready() của StatsComponent mới chạy
	return unit

func _calc(attacker: Node, power: float, atk_elem: Constants.Element,
		target_elem: Constants.Element, defense := 0.0, thorn_bonus := 0.0) -> float:
	var target := _make_unit(defense)
	var target_stats: StatsComponent = target.get_node("StatsComponent")
	if thorn_bonus > 0.0:
		target_stats.add_modifier(S.DAMAGE_TAKEN, Op.PERCENT_ADD, thorn_bonus, &"status:thorn")

	var packet := DamagePacket.new()
	packet.source = attacker
	packet.power = power
	packet.element = atk_elem

	var result := DamageCalculator.calculate(packet, target_stats, target_elem)
	target.queue_free()
	return result.amount

func _check(label: String, actual: float, expected: float) -> void:
	if is_equal_approx(actual, expected):
		_pass += 1
		print("  ĐÚNG  %s: %.2f" % [label, actual])
	else:
		_fail += 1
		push_error("  SAI   %s: ra %.2f, mong đợi %.2f" % [label, actual, expected])
