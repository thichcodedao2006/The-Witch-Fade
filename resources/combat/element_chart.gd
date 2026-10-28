# res://combat/element_chart.gd
class_name ElementChart
extends Resource

enum Relation { NEUTRAL, COUNTERS, SAME, COUNTERED }

@export_group("Bảng khắc chế: mỗi hệ khắc hệ nào")
@export var kim_counters: Constants.Element = Constants.Element.MOC
@export var moc_counters: Constants.Element = Constants.Element.THO
@export var thuy_counters: Constants.Element = Constants.Element.HOA
@export var hoa_counters: Constants.Element = Constants.Element.MOC
@export var tho_counters: Constants.Element = Constants.Element.THUY

@export_group("Hệ số sát thương")
@export var damage_counters := 1.25      # hệ đòn khắc hệ quái
@export var damage_countered := 0.8      # hệ quái khắc hệ đòn (docx Skill §2.4)
@export var damage_same := 1.0           # cùng hệ (decisions.md 26/10: x1,0 thay x0,9)
@export var damage_neutral := 1.0

@export_group("Hệ số thời gian khống chế")
@export var control_counters := 1.25
@export var control_countered := 0.75
@export var control_same := 1.0
@export var control_neutral := 1.0

const E := Constants.Element

## Tương sinh: chỉ dùng cho phản ứng hiệu ứng (Mộc sinh Hỏa = Bùng Cháy),
## KHÔNG ảnh hưởng hệ số sát thương giữa các hệ.
const GENERATES := {
	E.MOC: E.HOA, E.HOA: E.THO, E.THO: E.KIM, E.KIM: E.THUY, E.THUY: E.MOC,
}

func counters(attack: Constants.Element, target: Constants.Element) -> bool:
	return _counter_of(attack) == target

func get_relation(attack: Constants.Element, target: Constants.Element) -> Relation:
	if attack == E.NONE or target == E.NONE:
		return Relation.NEUTRAL
	if attack == target:
		return Relation.SAME
	if counters(attack, target):
		return Relation.COUNTERS
	if counters(target, attack):
		return Relation.COUNTERED
	return Relation.NEUTRAL

func get_damage_multiplier(attack: Constants.Element, target: Constants.Element) -> float:
	match get_relation(attack, target):
		Relation.COUNTERS: return damage_counters
		Relation.COUNTERED: return damage_countered
		Relation.SAME: return damage_same
	return damage_neutral

func get_control_multiplier(attack: Constants.Element, target: Constants.Element) -> float:
	match get_relation(attack, target):
		Relation.COUNTERS: return control_counters
		Relation.COUNTERED: return control_countered
		Relation.SAME: return control_same
	return control_neutral

static func generates(a: Constants.Element, b: Constants.Element) -> bool:
	return GENERATES.get(a) == b

func _counter_of(element: Constants.Element) -> Constants.Element:
	match element:
		E.KIM: return kim_counters
		E.MOC: return moc_counters
		E.THUY: return thuy_counters
		E.HOA: return hoa_counters
		E.THO: return tho_counters
	return E.NONE
