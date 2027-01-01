class_name StatsComponent
extends Node3D

## Giữ lượng tối đa hoặc các thay đổi lên lượng tối đa
## Các component tương ứng sẽ được cập nhật dựa trên lượng tối đa này

signal stat_changed(stat: Constants.Stat, value: float)

@export_group("Chỉ số gốc")
@export var base_max_health := 100.0
@export var base_max_mana := 100.0
@export var base_mana_regen := 4.0
@export var base_spell_damage := 100.0
@export var base_defense := 0.0
@export var base_move_speed := 6.0

var _base: Dictionary = {}                 # Stat -> float
var _cache: Dictionary = {}                # Stat -> float (giá trị cuối)
var _mods: Array[StatModifier] = []

func _ready() -> void:
	var S := Constants.Stat
	_base = {
		S.MAX_HEALTH: base_max_health,
		S.MAX_MANA: base_max_mana,
		S.MANA_REGEN: base_mana_regen,
		S.SPELL_DAMAGE: base_spell_damage,
		S.DEFENSE: base_defense,
		S.MOVE_SPEED: base_move_speed,
		S.DAMAGE_DEALT: 1.0,
		S.DAMAGE_TAKEN: 1.0,
		S.DAMAGE_KIM: 1.0,
		S.DAMAGE_MOC: 1.0,
		S.DAMAGE_THUY: 1.0,
		S.DAMAGE_HOA: 1.0,
		S.DAMAGE_THO: 1.0,
		S.ATTACK_SPEED: 1.0,
		S.COOLDOWN: 1.0,
		S.POISON_DAMAGE: 1.0,
		S.POISON_DURATION: 1.0,
		S.ENTANGLE_DURATION: 1.0,
	}
	for stat in _base:
		_cache[stat] = _compute(stat)

func _physics_process(delta: float) -> void:
	if _mods.is_empty():
		return
	var changed := {}
	for i in range(_mods.size() - 1, -1, -1):
		var m := _mods[i]
		if not m.is_timed():
			continue
		m.time_left -= delta
		if m.time_left <= 0.0:
			changed[m.stat] = true
			_mods.remove_at(i)
	for stat in changed:
		_refresh(stat)

# ---------- Đọc giá trị ----------

func get_value(stat: Constants.Stat) -> float:
	return _cache.get(stat, 0.0)

func get_base(stat: Constants.Stat) -> float:
	return _base.get(stat, 0.0)

## Hệ số sát thương theo hệ. Hệ NONE luôn trả về 1.0.
func get_element_damage(element: Constants.Element) -> float:
	match element:
		Constants.Element.KIM: return get_value(Constants.Stat.DAMAGE_KIM)
		Constants.Element.MOC: return get_value(Constants.Stat.DAMAGE_MOC)
		Constants.Element.THUY: return get_value(Constants.Stat.DAMAGE_THUY)
		Constants.Element.HOA: return get_value(Constants.Stat.DAMAGE_HOA)
		Constants.Element.THO: return get_value(Constants.Stat.DAMAGE_THO)
	return 1.0

# ---------- Chỉ số gốc (lên cấp) ----------

func set_base(stat: Constants.Stat, value: float) -> void:
	_base[stat] = value
	_refresh(stat)

# ---------- Thêm / gỡ modifier ----------

## Thêm modifier. Mỗi cặp (nguồn, chỉ số) chỉ có một modifier:
## gọi lại với cùng nguồn sẽ thay giá trị và làm mới thời hạn.
func add_modifier(stat: Constants.Stat, op: Constants.ModifierOp, value: float,
		source: StringName, duration := -1.0, stack_group := &"") -> StatModifier:
	var m := StatModifier.new()
	m.stat = stat
	m.op = op
	m.value = value
	m.duration = duration
	m.stack_group = stack_group
	return _insert(m, source)

## Thêm modifier khai báo sẵn trong file .tres (trang bị, skill).
## Resource được nhân bản để không làm hỏng file gốc.
func add_modifier_resource(template: StatModifier, source: StringName) -> StatModifier:
	return _insert(template.duplicate(), source)

func remove_by_source(source: StringName) -> void:
	var changed := {}
	for i in range(_mods.size() - 1, -1, -1):
		if _mods[i].source == source:
			changed[_mods[i].stat] = true
			_mods.remove_at(i)
	for stat in changed:
		_refresh(stat)

func has_source(source: StringName) -> bool:
	for m in _mods:
		if m.source == source:
			return true
	return false

## Gỡ mọi modifier có thời hạn (dùng khi chết hoặc hồi sinh).
## Modifier vĩnh viễn như trang bị được giữ lại.
func clear_timed_modifiers() -> void:
	var changed := {}
	for i in range(_mods.size() - 1, -1, -1):
		if _mods[i].is_timed():
			changed[_mods[i].stat] = true
			_mods.remove_at(i)
	for stat in changed:
		_refresh(stat)

# ---------- Nội bộ ----------

func _insert(m: StatModifier, source: StringName) -> StatModifier:
	for i in range(_mods.size() - 1, -1, -1):
		if _mods[i].source == source and _mods[i].stat == m.stat:
			_mods.remove_at(i)
	m.source = source
	m.time_left = m.duration
	_mods.append(m)
	_refresh(m.stat)
	return m

func _refresh(stat: Constants.Stat) -> void:
	var old: float = _cache.get(stat, 0.0)
	var new_value := _compute(stat)
	_cache[stat] = new_value
	if not is_equal_approx(old, new_value):
		stat_changed.emit(stat, new_value)

## (gốc + tổng cộng thẳng) × (1 + tổng cộng %) × (tích các hệ số nhân)
func _compute(stat: Constants.Stat) -> float:
	var applied: Array[StatModifier] = []
	var strongest := {}                      # stack_group -> StatModifier
	for m in _mods:
		if m.stat != stat:
			continue
		if m.stack_group == &"":
			applied.append(m)
		elif not strongest.has(m.stack_group) or m.strength() > strongest[m.stack_group].strength():
			strongest[m.stack_group] = m
	for m in strongest.values():
		applied.append(m)

	var flat := 0.0
	var percent := 0.0
	var mult := 1.0
	for m in applied:
		match m.op:
			Constants.ModifierOp.FLAT: flat += m.value
			Constants.ModifierOp.PERCENT_ADD: percent += m.value
			Constants.ModifierOp.MULTIPLY: mult *= m.value
	return (get_base(stat) + flat) * (1.0 + percent) * mult
