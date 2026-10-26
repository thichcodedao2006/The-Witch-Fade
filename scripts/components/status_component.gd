# res://components/status_component.gd
class_name StatusComponent
extends Node

signal status_applied(data: StatusData, stacks: int)
signal status_removed(data: StatusData)

class ActiveStatus:
	var data: StatusData
	var stacks := 1
	var time_left := 0.0
	var source: Node

var _active: Dictionary = {}               # id -> ActiveStatus
var _reaction_cooldowns: Dictionary = {}   # reaction id -> giây còn lại

func _physics_process(delta: float) -> void:
	for id in _active.keys():
		var s: ActiveStatus = _active[id]
		s.time_left -= delta
		if s.time_left <= 0.0:
			remove(id)
	for id in _reaction_cooldowns.keys():
		_reaction_cooldowns[id] -= delta
		if _reaction_cooldowns[id] <= 0.0:
			_reaction_cooldowns.erase(id)

# ---------- Áp / gỡ ----------

func apply(data: StatusData, source: Node, stacks := 1, duration_mult := 1.0) -> void:
	var duration := data.duration * duration_mult
	var s: ActiveStatus = _active.get(data.id)
	if s == null:
		s = ActiveStatus.new()
		s.data = data
		s.stacks = mini(stacks, data.max_stacks)
		s.time_left = duration
		_active[data.id] = s
	else:
		match data.stack_rule:
			Constants.StackRule.ADD_STACK:
				s.stacks = mini(s.stacks + stacks, data.max_stacks)
				s.time_left = duration
			Constants.StackRule.REFRESH:
				s.time_left = duration
			Constants.StackRule.KEEP_HIGHEST:
				s.time_left = maxf(s.time_left, duration)
	s.source = source
	status_applied.emit(data, s.stacks)
	EventBus.status_applied.emit(owner, data.id, s.stacks)

func remove(id: StringName) -> void:
	if not _active.has(id):
		return
	var s: ActiveStatus = _active[id]
	_active.erase(id)
	status_removed.emit(s.data)
	EventBus.status_removed.emit(owner, id)

func remove_with_tags(tags: Array[StringName]) -> void:
	for id in _active.keys():
		if _has_any(_active[id].data.tags, tags):
			remove(id)

# ---------- Truy vấn ----------

func has_status(id: StringName) -> bool:
	return _active.has(id)

func has_any_tag(tags: Array[StringName]) -> bool:
	for s in _active.values():
		if _has_any(s.data.tags, tags):
			return true
	return false

func get_stacks_with_tag(tag: StringName) -> int:
	var total := 0
	for s in _active.values():
		if tag in s.data.tags:
			total += s.stacks
	return total

func get_active() -> Array:
	return _active.values()

# ---------- Hồi phản ứng (3 giây mỗi mục tiêu) ----------

func is_reaction_ready(reaction_id: StringName) -> bool:
	return not _reaction_cooldowns.has(reaction_id)

func start_reaction_cooldown(reaction_id: StringName, seconds: float) -> void:
	_reaction_cooldowns[reaction_id] = seconds

func _has_any(a: Array[StringName], b: Array[StringName]) -> bool:
	for t in a:
		if t in b:
			return true
	return false
