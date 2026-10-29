class_name SkillCaster
extends Node

const SLOT_COUNT := 4

## ========== SIGNAL ==========
signal skill_cast(data: SkillData, level: int)
signal cast_failed(data: SkillData, reason: StringName)   # &"cooldown", &"mana", &"locked"
signal aim_started(data: SkillData)
signal aim_ended(data: SkillData, casted: bool)
signal loadout_changed

@export_group("Thanh skill")
@export var basic: SkillData ## Skill mặc định của player
@export var equipped: Array[SkillData] = [null, null, null, null]
## Số skill ulti tối đa được gắn cùng lúc.
@export var max_ultimates := 1

@export_group("Input")
@export var input_enabled := true
@export var basic_action: StringName = &"attack"
## Action cho từng ô trong `slots`, cùng thứ tự.
@export var slot_actions: Array[StringName] = [&"skill_1", &"skill_2", &"skill_3", &"skill_4"]
@export var ultimate_action: StringName = &"ultimate"
@export var cancel_action: StringName = &"skill_cancel"

@export_group("Nhắm")
@export var aim_indicator_scene: PackedScene = preload("res://scenes/ui/aim_indicator/skill_aim_indicator.tscn")

@onready var _inventory: SkillInventory = get_parent().get_node_or_null("SkillInventory")
@onready var _character: BaseCharacter = get_parent() as BaseCharacter

## Kết quả nhắm: hướng (XZ, chuẩn hóa) và điểm đặt vùng.
class Aim:
	var dir := Vector3.MODEL_FRONT
	var target := Vector3.ZERO

var _cooldowns: Dictionary = {}         # skill id -> giây còn lại
var _cooldown_totals: Dictionary = {}   # skill id -> tổng thời gian hồi của lần dùng gần nhất
var _aiming: SkillData = null
var _aiming_action: StringName = &""
var _indicator: SkillAimIndicator

func _ready() -> void:
	print("equipped: ", equipped.map(func(s): return s.id if s else "trống"))
	print("slot_actions: ", slot_actions)
	cast_failed.connect(func(data, reason): print("Không dùng được %s: %s" % [data.id, reason]))
	if _character == null:
		push_error("SkillCaster phải là con trực tiếp của một BaseCharacter")
		set_physics_process(false)
		return
	if aim_indicator_scene:
		_indicator = aim_indicator_scene.instantiate()
		add_child(_indicator)

func _physics_process(delta: float) -> void:
	_tick_cooldowns(delta)
	if input_enabled:
		_read_input()
	if _aiming:
		_update_aim()

# =================== API công khai ===================

## Cho AI hoặc code khác thi triển skill với hướng và điểm đặt cho trước.
func cast_skill(data: SkillData, dir: Vector3, target: Vector3) -> bool:
	var aim := Aim.new()
	aim.dir = dir.normalized()
	aim.target = target
	return _try_cast(data, aim)

## Gắn skill vào ô. Trả về &"" nếu thành công, hoặc lý do thất bại.
func equip(slot: int, id: StringName) -> StringName:
	if slot < 0 or slot >= SLOT_COUNT:
		return &"invalid_slot"
	var data := SkillDB.get_skill(id)
	if data == null:
		return &"unknown"
	if _inventory and not _inventory.has_skill(id):
		return &"not_owned"

	# Skill đã nằm ở ô khác thì chuyển sang ô mới
	var old_slot := equipped.find(data)
	if old_slot != -1 and old_slot != slot:
		equipped[old_slot] = null

	if data.is_ultimate():
		var count := 0
		for i in SLOT_COUNT:
			if i != slot and equipped[i] and equipped[i].is_ultimate():
				count += 1
		if count >= max_ultimates:
			return &"too_many_ultimates"

	equipped[slot] = data
	loadout_changed.emit()
	return &""
	
func unequip(slot: int) -> void:
	if slot >= 0 and slot < SLOT_COUNT and equipped[slot] != null:
		equipped[slot] = null
		loadout_changed.emit()

## Danh sách ô cho HUD: [{ "data": SkillData, "action": StringName, "is_ultimate": bool }, …]
## Ô đầu tiên là đòn nền, tiếp theo là 4 ô skill. Ô trống có "data" = null.
func get_bar_entries() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	out.append({"data": basic, "action": basic_action, "is_ultimate": false})
	for i in equipped.size():
		var data: SkillData = equipped[i]
		out.append({
			"data": data,
			"action": _slot_action(i),
			"is_ultimate": data != null and data.is_ultimate(),
		})
	return out

func get_level(data: SkillData) -> int:
	if _inventory == null:
		return data.min_level              # enemy không có kho: dùng cấp thấp nhất
	return data.clamp_level(_inventory.get_level(data.id))

func get_cooldown_left(data: SkillData) -> float:
	return _cooldowns.get(data.id, 0.0)

## Tỉ lệ hồi chiêu còn lại: 1 = vừa dùng, 0 = sẵn sàng.
func get_cooldown_ratio(data: SkillData) -> float:
	var total: float = _cooldown_totals.get(data.id, 0.0)
	if total <= 0.0:
		return 0.0
	return clampf(get_cooldown_left(data) / total, 0.0, 1.0)

## Đủ Mana cho cấp hiện tại của skill không.
func can_afford(data: SkillData) -> bool:
	var mana := _character.mana
	return mana == null or mana.has_mana(data.get_mana_cost(get_level(data)))

func is_aiming() -> bool:
	return _aiming != null

func get_aiming_skill() -> SkillData:
	return _aiming

## Hủy nhắm (cutscene, bị choáng…).
func cancel_aim() -> void:
	if _aiming:
		_end_aim(false)

# =================== Input ===================

func _read_input() -> void:
	if _aiming and _has_action(cancel_action) and Input.is_action_just_pressed(cancel_action):
		cancel_aim()
		return

	for i in equipped.size():
		_check_press(equipped[i], _slot_action(i))

	if _aiming and not Input.is_action_pressed(_aiming_action):
		_release_aim()                    # thả phím (kể cả lỡ mất sự kiện just_released)

	if _aiming == null and basic and _has_action(basic_action) and Input.is_action_pressed(basic_action):
		if get_cooldown_left(basic) <= 0.0 and _character.can_use_skills():
			_try_cast(basic, _compute_aim(basic))

func _check_press(data: SkillData, action: StringName) -> void:
	if data and _has_action(action) and Input.is_action_just_pressed(action):
		_begin_aim(data, action)

# =================== Nhắm ===================

func _begin_aim(data: SkillData, action: StringName) -> void:
	var reason := _check(data)
	if reason != &"":
		cast_failed.emit(data, reason)
		return
	if _aiming:
		_end_aim(false)
	_aiming = data
	_aiming_action = action
	if _indicator:
		_indicator.show_for(data, get_level(data))
	aim_started.emit(data)
	_update_aim()

func _update_aim() -> void:
	if not _character.can_use_skills():
		cancel_aim()
		return
	var aim := _compute_aim(_aiming)
	if _indicator:
		var origin := _character.get_cast_origin(_aiming.cast_point, aim.dir)
		origin.y = _character.global_position.y          # chỉ báo vẽ trên mặt đất
		_indicator.update_aim(origin, aim.dir, aim.target)
	_face(aim.dir)

func _release_aim() -> void:
	var data := _aiming
	var casted := _try_cast(data, _compute_aim(data))
	_end_aim(casted)

func _end_aim(casted: bool) -> void:
	var data := _aiming
	_aiming = null
	_aiming_action = &""
	if _indicator:
		_indicator.hide_indicator()
	aim_ended.emit(data, casted)

## Hướng = từ người dùng tới con trỏ chiếu xuống mặt phẳng ngang tại chân.
## Điểm đặt = con trỏ, kẹp trong target_range (skill có target_range = 0: tại chân người dùng).
func _compute_aim(data: SkillData) -> Aim:
	var aim := Aim.new()
	var origin := _character.global_position
	aim.dir = _character.forward()
	aim.target = origin
	var mouse: Variant = _mouse_ground_point()
	if mouse == null:
		return aim
	var to: Vector3 = mouse - origin
	to.y = 0.0
	if to.length() > 0.1:
		aim.dir = to.normalized()
	if data.target_range > 0.0:
		if to.length() > data.target_range:
			to = to.normalized() * data.target_range
		aim.target = origin + to
	return aim

func _mouse_ground_point() -> Variant:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return null
	var mp := get_viewport().get_mouse_position()
	var plane := Plane(Vector3.UP, _character.global_position.y)
	return plane.intersects_ray(cam.project_ray_origin(mp), cam.project_ray_normal(mp))

func _face(dir: Vector3) -> void:
	var origin := _character.global_position
	_character.change_direction(BaseCharacter.direction_to(origin, origin + dir))

# =================== Thi triển ===================

## Lý do không thi triển được, hoặc &"" nếu được.
func _check(data: SkillData) -> StringName:
	if data == null or data.scene == null or not _character.can_use_skills():
		return &"locked"
	if _cooldowns.has(data.id):
		return &"cooldown"
	if not can_afford(data):
		return &"mana"
	return &""

func _try_cast(data: SkillData, aim: Aim) -> bool:
	var reason := _check(data)
	if reason != &"":
		cast_failed.emit(data, reason)
		return false
	var level := get_level(data)
	if _character.mana:
		_character.mana.spend(data.get_mana_cost(level))
	_face(aim.dir)

	var instance: SkillInstance = data.scene.instantiate()
	instance.setup(_character, data, level, aim.dir, aim.target)
	_world().add_child(instance)

	if data.cast_lock > 0.0:
		_character.lock_movement(data.cast_lock)
	var cd := data.get_cooldown(level)
	if cd > 0.0:
		_cooldowns[data.id] = cd
		_cooldown_totals[data.id] = cd
	skill_cast.emit(data, level)
	EventBus.skill_cast.emit(_character, data.id)
	return true

# =================== Nội bộ ===================

func _tick_cooldowns(delta: float) -> void:
	for id in _cooldowns.keys():
		_cooldowns[id] -= delta
		if _cooldowns[id] <= 0.0:
			_cooldowns.erase(id)
			_cooldown_totals.erase(id)

func _slot_action(index: int) -> StringName:
	return slot_actions[index] if index < slot_actions.size() else &""

func _has_action(action: StringName) -> bool:
	return action != &"" and InputMap.has_action(action)

func _world() -> Node:
	return _character.get_parent() if _character.get_parent() else get_tree().current_scene
