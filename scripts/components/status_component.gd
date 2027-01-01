class_name StatusComponent
extends Node

## Quản lý hiệu ứng đang có trên một nhân vật: cộng dồn, thời hạn, modifier chỉ số,
## sát thương theo thời gian (DoT), khóa di chuyển, miễn nhiễm, quy tắc boss và VFX.

signal status_applied(data: StatusData, stacks: int)
signal status_removed(data: StatusData)

class ActiveStatus:
	var data: StatusData
	var stacks := 1
	var time_left := 0.0
	var tick_left := 0.0
	var source: Node
	var vfx: Node3D

## Boss áp dụng StatusData.boss_rule (miễn Trói, đổi thành Chậm…).
@export var is_boss := false
## Mini-boss: thời gian hiệu ứng nhân StatusData.miniboss_duration_mult.
@export var is_miniboss := false

@onready var _stats: StatsComponent = _find(&"StatsComponent") as StatsComponent
@onready var _health: HealthComponent = _find(&"HealthComponent") as HealthComponent

var _active: Dictionary = {}               # id -> ActiveStatus
var _reaction_cooldowns: Dictionary = {}   # reaction id -> giây còn lại
var _immune: Dictionary = {}               # status id -> giây miễn nhiễm còn lại
var resistances: Dictionary = {}       # id hiệu ứng -> tỉ lệ kháng (0.5 = 50%, 1.0 = miễn)

func _physics_process(delta: float) -> void:
	for id in _active.keys():
		if not _active.has(id):                 # bị gỡ trong lúc lặp (chết → clear)
			continue
		var s: ActiveStatus = _active[id]
		if s.data.damage_per_second > 0.0:
			s.tick_left -= delta
			if s.tick_left <= 0.0:
				s.tick_left += s.data.tick_interval
				_tick(s)
				if not _active.has(id):
					continue
		s.time_left -= delta
		if s.time_left <= 0.0:
			remove(id)
	_count_down(_reaction_cooldowns, delta)
	_count_down(_immune, delta)

# ---------- Áp / gỡ ----------

func apply(data: StatusData, source: Node, stacks := 1, duration_mult := 1.0) -> void:
	if _health and _health.is_dead:             # đòn kết liễu không để lại hiệu ứng trên xác
		return
	if is_boss:
		match data.boss_rule:
			Constants.BossRule.IMMUNE:
				return
			Constants.BossRule.CONVERT_TO_SLOW:
				if data.boss_replacement:
					apply(data.boss_replacement, source, stacks, duration_mult)
				return
	if _immune.has(data.id):
		return

	var duration := data.duration * duration_mult
	if data.tags.has(&"poison"):
		duration *= _source_stat(source, Constants.Stat.POISON_DURATION)
	if data.tags.has(&"entangle"):
		duration *= _source_stat(source, Constants.Stat.ENTANGLE_DURATION)
	if is_boss:
		duration *= data.boss_duration_mult
	elif is_miniboss:
		duration *= data.miniboss_duration_mult
	var s: ActiveStatus = _active.get(data.id)
	if s == null:
		s = ActiveStatus.new()
		s.data = data
		s.stacks = mini(stacks, data.max_stacks)
		s.time_left = duration
		s.tick_left = data.tick_interval
		_active[data.id] = s
		_spawn_vfx(s)
	else:
		s.data = data                       # bản mới có thể mạnh hơn (Lv2 trói lâu hơn)
		match data.stack_rule:
			Constants.StackRule.ADD_STACK:
				s.stacks = mini(s.stacks + stacks, data.max_stacks)
				s.time_left = duration
			Constants.StackRule.REFRESH:
				s.time_left = duration
			Constants.StackRule.KEEP_HIGHEST:
				s.time_left = maxf(s.time_left, duration)
	s.source = source
	_clear_modifiers(s.data.id)
	_sync_modifiers(s)
	status_applied.emit(data, s.stacks)
	EventBus.status_applied.emit(owner, data.id, s.stacks)

func remove(id: StringName) -> void:
	if not _active.has(id):
		return
	var s: ActiveStatus = _active[id]
	_active.erase(id)
	_clear_modifiers(id)
	if is_instance_valid(s.vfx):
		if s.vfx.has_method("finish"):
			s.vfx.finish()
		else:
			s.vfx.queue_free()
	if s.data.immunity_after > 0.0:
		_immune[id] = s.data.immunity_after
	status_removed.emit(s.data)
	EventBus.status_removed.emit(owner, id)

func remove_with_tags(tags: Array[StringName]) -> void:
	for id in _active.keys():
		if _has_any(_active[id].data.tags, tags):
			remove(id)

## Trúng đòn trực tiếp: gỡ các hiệu ứng break_on_direct_hit (Ngủ tỉnh dậy). DoT không đi qua đây.
func break_on_hit() -> void:
	for id in _active.keys():
		if _active.has(id) and _active[id].data.break_on_direct_hit:
			remove(id)

## Gỡ hết (khi chết / hồi sinh).
func clear() -> void:
	for id in _active.keys():
		remove(id)
	_immune.clear()

# ---------- Truy vấn ----------

func has_status(id: StringName) -> bool:
	return _active.has(id)

func get_stacks(id: StringName) -> int:
	return _active[id].stacks if _active.has(id) else 0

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

## true khi có hiệu ứng khóa di chuyển (Trói, Choáng, Ngủ).
func is_rooted() -> bool:
	for s in _active.values():
		if s.data.blocks_movement or s.data.blocks_actions:
			return true
	return false

## true khi có hiệu ứng khóa cả ra đòn (Choáng, Ngủ).
func is_stunned() -> bool:
	for s in _active.values():
		if s.data.blocks_actions:
			return true
	return false

func get_active() -> Array:
	return _active.values()

## true nếu hiệu ứng bị kháng (không được áp).
func resists(id: StringName) -> bool:
	var chance: float = resistances.get(id, 0.0)
	return chance > 0.0 and randf() < chance

# ---------- Hồi phản ứng (3 giây mỗi mục tiêu) ----------

func is_reaction_ready(reaction_id: StringName) -> bool:
	return not _reaction_cooldowns.has(reaction_id)

func start_reaction_cooldown(reaction_id: StringName, seconds: float) -> void:
	_reaction_cooldowns[reaction_id] = seconds

# ---------- Nội bộ ----------

## Mỗi modifier một source riêng ("status:<id>:<i>"), vì StatsComponent chỉ giữ
## một modifier cho mỗi cặp (source, stat).
func _mod_source(id: StringName, index: int) -> StringName:
	return StringName("status:%s:%d" % [id, index])

func _clear_modifiers(id: StringName) -> void:
	if _stats == null:
		return
	for i in 8:                                  # một hiệu ứng không có quá 8 modifier
		_stats.remove_by_source(_mod_source(id, i))

## Áp lại modifier theo số tầng hiện tại (gọi lại cùng source sẽ thay giá trị cũ).
func _sync_modifiers(s: ActiveStatus) -> void:
	if _stats == null or s.data.modifiers.is_empty():
		return
	var half := is_boss and s.data.boss_rule == Constants.BossRule.HALF_EFFECT
	for i in s.data.modifiers.size():
		var m: StatModifier = s.data.modifiers[i]
		var value := m.value
		if s.data.modifiers_scale_with_stacks and m.op != Constants.ModifierOp.MULTIPLY:
			value *= s.stacks
		if half:
			value = 1.0 - (1.0 - value) * 0.5 if m.op == Constants.ModifierOp.MULTIPLY else value * 0.5
		_stats.add_modifier(m.stat, m.op, value, _mod_source(s.data.id, i), -1.0, m.stack_group)

const ENTANGLE_TAGS: Array[StringName] = [&"entangle"]

## Một nhịp DoT: trừ máu trực tiếp (không nhân hệ, không thủ), hiện số, hồi máu cho nguồn.
func _tick(s: ActiveStatus) -> void:
	if _health == null or _health.is_dead:
		return
	var packet := DamagePacket.new()
	packet.source = s.source if is_instance_valid(s.source) else null
	packet.skill_id = s.data.id
	var dot_mult := 1.15 if (s.data.tags.has(&"burn") and has_any_tag(ENTANGLE_TAGS)) else 1.0
	packet.power = s.data.damage_per_second * s.data.tick_interval * s.stacks * dot_mult
	if s.data.tags.has(&"poison"):
		packet.power *= _source_stat(packet.source, Constants.Stat.POISON_DAMAGE)
	packet.element = s.data.element
	packet.can_trigger_reaction = false
	packet.apply_element_relation = false
	packet.ignore_defense = true
	packet.tags = [&"dot"]
	if owner is Node3D:
		packet.hit_position = (owner as Node3D).global_position
	var result := DamageResult.new()
	result.packet = packet
	result.amount = packet.power
	var dealt := _health.take_damage(result.amount, packet.source)
	EventBus.damage_dealt.emit(owner, result)

	if s.data.heal_source_ratio > 0.0 and packet.source:
		var src_health := packet.source.get_node_or_null("HealthComponent") as HealthComponent
		if src_health:
			src_health.heal(dealt * s.data.heal_source_ratio)
		if s.data.tick_particle and owner is Node3D and packet.source is Node3D:
			Vfx.fly_particle(owner.get_parent(), s.data.tick_particle,
				(owner as Node3D).global_position + Vector3.UP, packet.source)

func _spawn_vfx(s: ActiveStatus) -> void:
	if s.data.vfx_scene and owner is Node3D:
		var fx: Node3D = s.data.vfx_scene.instantiate()
		owner.add_child(fx)
		fx.position = _vfx_position(s.data)
		s.vfx = fx
		return
	if s.data.vfx_frames == null or not (owner is Node3D):
		return
	var sprite := Vfx.make_sprite(s.data.vfx_frames, s.data.vfx_animation,
		s.data.vfx_pixel_size, s.data.vfx_offset)
	sprite.position = _vfx_position(s.data)
	sprite.sorting_offset = 0.1               # vẽ đè lên sprite nhân vật
	# Sprite nhân vật kéo độ sâu về phía camera (hit_flash: depth_pull / depth_bias) → bỏ depth test
	# để biểu tượng hiệu ứng không bị chính thân mục tiêu che.
	sprite.no_depth_test = true
	owner.add_child(sprite)
	sprite.play(s.data.vfx_animation)
	s.vfx = sprite

## Chỉ số của người gây hiệu ứng (trang bị cộng thêm). Không có thì 1.0.
func _source_stat(source: Node, stat: Constants.Stat) -> float:
	var st := source.get_node_or_null("StatsComponent") as StatsComponent if is_instance_valid(source) else null
	return st.get_value(stat) if st else 1.0

func _find(node_name: StringName) -> Node:
	return owner.get_node_or_null(NodePath(node_name)) if owner else null

func _count_down(dict: Dictionary, delta: float) -> void:
	for k in dict.keys():
		dict[k] -= delta
		if dict[k] <= 0.0:
			dict.erase(k)

func _has_any(a: Array[StringName], b: Array[StringName]) -> bool:
	for t in a:
		if t in b:
			return true
	return false

## Vị trí VFX (cục bộ so với mục tiêu) theo điểm neo của hiệu ứng.
## Đầu lấy từ HeadPoint của mục tiêu; không có thì mặc định 1,5 m.
func _vfx_position(data: StatusData) -> Vector3:
	var head := owner.get_node_or_null("HeadPoint") as Node3D
	var center := owner.get_node_or_null("CenterPoint") as Node3D
	var head_y := head.position.y if head else 1.5
	var y := 0.0
	match data.vfx_anchor:
		StatusData.VfxAnchor.HEAD:
			y = head_y
		StatusData.VfxAnchor.CENTER:
			y = center.position.y if center else head_y * 0.5
	return Vector3.UP * (y + data.vfx_height)
