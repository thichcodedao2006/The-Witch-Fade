# res://components/skill_caster.gd
class_name SkillCaster
extends Node

## Thi triển skill của một nhân vật.
## - equipped: các SkillInstance đang gắn (tạo từ scene). Bấm phím ô i → nhắm → thả → thi triển.
## - Mana, hồi chiêu, khóa di chuyển xử lý ở đây; số liệu đọc từ SkillData.
## - Quái: input_enabled = false, AI gọi cast_skill(data, dir, target).

const SLOT_COUNT := 4
## Trang bị giảm hồi chiêu tối đa 40%.
const MIN_COOLDOWN_SCALE := 0.6

signal skill_cast(data: SkillData, level: int)
signal cast_failed(data: SkillData, reason: StringName)   # &"cooldown", &"mana", &"locked"
signal aim_started(data: SkillData)
signal aim_ended(data: SkillData, casted: bool)
signal loadout_changed

@export_group("Thanh skill")
## Scene SkillInstance gắn sẵn khi vào game.
@export var basic_scene: PackedScene
@export var default_loadout: Array[PackedScene] = [null, null, null, null]
@export var max_ultimates := 1

@export_group("Input")
@export var input_enabled := true
@export var basic_action: StringName = &"attack"
@export var slot_actions: Array[StringName] = [&"skill_1", &"skill_2", &"skill_3", &"skill_4"]
@export var cancel_action: StringName = &"skill_cancel"

@export_group("Nhắm")
@export var aim_indicator_scene: PackedScene = preload("res://scenes/ui/aim_indicator/skill_aim_indicator.tscn")
## Lớp va chạm của sàn / mặt đất: điểm nhắm bám theo mặt đất thật dưới con trỏ.
@export_flags_3d_physics var ground_mask := 1
## Độ dài tia từ camera tìm mặt đất dưới con trỏ (m).
@export var aim_ray_length := 200.0
## Độ dốc tối thiểu (normal.y) để nhận làm mặt sàn khi nhắm (bỏ qua vách tường chắn camera).
@export_range(0.0, 1.0, 0.05) var min_ground_normal_y := Ground.DEFAULT_MIN_FLOOR_NORMAL_Y
## Sàn cao hơn chân nhân vật quá mức này (đỉnh tường, mái, vách đá…) cũng bỏ:
## camera nhìn chéo xuống, điểm chạm càng cao thì hướng bắn càng lệch về phía camera.
@export var aim_max_rise := 1.0

@export_group("Ngắm hướng bắn")
## Con trỏ nằm trên hình quái → ngắm thẳng vào chân quái đó.
@export var aim_snap_to_enemy := true
## Layer của HurtArea3D (hurt_area_3d.tscn đang để collision_layer = 4).
@export_flags_3d_physics var enemy_hurt_mask := 4
## Không trỏ trúng quái: chiếu chuột lên mặt phẳng cao hơn chân bấy nhiêu mét
## (≈ tâm thân quái / độ cao đạn bay) thay vì mặt đất.
@export var aim_dir_height := 1.0

class Aim:
	var dir := Vector3.MODEL_FRONT
	var target := Vector3.ZERO

## Điểm ngắm (Vector3) do nguồn khác con trỏ đặt, vd. điều khiển cảm ứng. null: ngắm theo con trỏ.
var aim_point_override: Variant = null
var basic: SkillInstance
## Tạm khóa đòn đánh thường (vòng chọn hệ đang mở: chuột trái chỉ dùng để bấm ô).
var block_basic := false
var equipped: Array[SkillInstance] = []
var _others: Dictionary = {}                 # id -> SkillInstance (đòn quái, gọi bằng code)
var _cooldowns: Dictionary = {}              # id -> giây còn lại
var _cooldown_totals: Dictionary = {}        # id -> tổng thời gian hồi lần dùng gần nhất

var _aiming_slot := -1
var _aim_started_at := 0.0                   # giây thật lúc bắt đầu giữ phím (skill tụ lực đọc)
var _indicator: SkillAimIndicator

@onready var _inventory: SkillInventory = get_parent().get_node_or_null("SkillInventory")
@onready var _character: BaseCharacter = get_parent() as BaseCharacter

func _ready() -> void:
	if _character == null:
		push_error("SkillCaster phải là con trực tiếp của một BaseCharacter")
		set_physics_process(false)
		return
	equipped.resize(SLOT_COUNT)
	basic = _create_from_scene(basic_scene)
	for i in mini(default_loadout.size(), SLOT_COUNT):
		equipped[i] = _create_from_scene(default_loadout[i])
	if aim_indicator_scene:
		_indicator = aim_indicator_scene.instantiate()
		add_child(_indicator)

func _physics_process(delta: float) -> void:
	_tick_cooldowns(delta)
	var blocked_by_dialog := DialogManager.is_running() or CutsceneDirector.is_playing()
	if blocked_by_dialog and _aiming_slot != -1:
		cancel_aim()
	if input_enabled and not blocked_by_dialog:
		_read_input()
	if _aiming_slot != -1:
		_update_aim()

# =================== API công khai ===================

## Lý do không dùng được skill, hoặc &"" nếu được.
func can_cast(data: SkillData) -> StringName:
	if data == null or not _character.can_use_skills():
		return &"locked"
	if _character.is_in_group(Constants.Groups.PLAYER) \
			and (DialogManager.is_running() or CutsceneDirector.is_playing()):
		return &"locked"
	if _cooldowns.has(data.id):
		return &"cooldown"
	var mana := _character.mana
	if mana and not mana.has_mana(_mana_cost(data)):
		return &"mana"
	return &""

func get_level(data: SkillData) -> int:
	if _inventory == null:
		return data.min_level
	return data.clamp_level(_inventory.get_level(data.id))
	
## SkillInstance đang giữ skill id (đòn nền, ô 1..4 hoặc đòn gọi bằng code).
func get_instance(id: StringName) -> SkillInstance:
	return _find_instance(id)

func get_cooldown_left(data: SkillData) -> float:
	return _cooldowns.get(data.id, 0.0)

## 1 = vừa dùng, 0 = sẵn sàng.
func get_cooldown_ratio(data: SkillData) -> float:
	var total: float = _cooldown_totals.get(data.id, 0.0)
	return clampf(get_cooldown_left(data) / total, 0.0, 1.0) if total > 0.0 else 0.0

## Phần còn lại của cửa sổ combo (1 → 0); 0 = không trong combo. HUD vẽ vòng quanh ô skill.
func get_combo_ratio(data: SkillData) -> float:
	var inst := _find_instance(data.id) if data else null
	return inst.get_combo_ratio() if inst else 0.0

## Mana cho lần thi triển kế tiếp: hỏi SkillInstance (vd. hạt ném tiếp trong combo miễn phí).
func _mana_cost(data: SkillData) -> float:
	var level := get_level(data)
	var inst := _find_instance(data.id)
	return inst.get_mana_cost(level) if inst else data.get_mana_cost(level)

## Xóa hồi chiêu ngay (vd. đòn gồng bị ngắt thì không bắt chờ).
func clear_cooldown(id: StringName) -> void:
	_cooldowns.erase(id)
	_cooldown_totals.erase(id)

## Đặt hồi chiêu = seconds tính từ bây giờ (skill vận: hồi chiêu bắt đầu khi kết thúc).
func start_cooldown(id: StringName, seconds: float) -> void:
	if seconds <= 0.0:
		clear_cooldown(id)
		return
	seconds *= _cooldown_scale(id)
	_cooldowns[id] = seconds
	_cooldown_totals[id] = seconds

## Hướng / điểm ngắm theo chuột lúc này (skill vận đọc mỗi frame).
func peek_aim(data: SkillData) -> Aim:
	return _compute_aim(data)

func execute_slot(index: int, dir: Vector3, target: Vector3) -> bool:
	if index < 0 or index >= SLOT_COUNT:
		return false
	return _try_execute(equipped[index], _make_aim(dir, target))

## Cho AI hoặc code khác thi triển một skill bất kỳ (không cần gắn vào ô).
## Dùng thẳng data truyền vào, không tra SkillDB: đòn của quái nằm ngoài thư viện skill người chơi.
func cast_skill(data: SkillData, dir: Vector3, target: Vector3) -> bool:
	if data == null:
		return false
	var inst: SkillInstance = _others.get(data.id)
	if inst == null:
		inst = _find_instance(data.id)
	if inst == null:
		if data.scene == null:
			push_warning("SkillCaster: skill '%s' chưa gán scene" % data.id)
			return false
		inst = _create_from_scene(data.scene, data)
		if inst == null:
			return false
		_others[data.id] = inst
	return _try_execute(inst, _make_aim(dir, target))

## Gắn skill vào ô theo id. Trả về &"" nếu thành công, hoặc lý do thất bại.
func equip(slot: int, id: StringName) -> StringName:
	if slot < 0 or slot >= SLOT_COUNT:
		return &"invalid_slot"
	var data := SkillDB.get_skill(id)
	if data == null:
		return &"unknown"
	if _inventory and not _inventory.has_skill(id):
		return &"not_owned"
	if data.is_ultimate():
		var count := 0
		for i in SLOT_COUNT:
			var s := equipped[i]
			if i != slot and s and s.data and s.data.is_ultimate() and s.data.id != id:
				count += 1
		if count >= max_ultimates:
			return &"too_many_ultimates"
	if _aiming_slot == slot:
		cancel_aim()

	var inst: SkillInstance = null
	var old_slot := _slot_of(id)
	if old_slot != -1:                          # đã ở ô khác: chuyển sang
		inst = equipped[old_slot]
		equipped[old_slot] = null
	else:
		inst = _create_from_id(id)
		if inst == null:
			return &"no_scene"

	if equipped[slot] and equipped[slot] != inst:
		equipped[slot].queue_free()
	equipped[slot] = inst
	loadout_changed.emit()
	return &""

## Đổi đòn nền (đòn đánh thường, basic_action). Chỉ nhận skill loại BASIC.
## Trả về &"" nếu thành công, hoặc lý do thất bại.
func set_basic(id: StringName) -> StringName:
	if basic and basic.skill_id == id:
		return &""
	var data := SkillDB.get_skill(id)
	if data == null:
		return &"unknown"
	if not data.is_basic():
		return &"not_basic"
	var inst := _create_from_id(id)
	if inst == null:
		return &"no_scene"
	if basic:
		basic.queue_free()
	basic = inst
	loadout_changed.emit()
	return &""

func unequip(slot: int) -> void:
	if slot < 0 or slot >= SLOT_COUNT or equipped[slot] == null:
		return
	if _aiming_slot == slot:
		cancel_aim()
	equipped[slot].queue_free()
	equipped[slot] = null
	loadout_changed.emit()

## Cho HUD: [đòn nền, ô 1..4]. Ô trống là null.
## inst.get_skill_data() lấy icon/tên; get_cooldown_ratio(inst.get_skill_data()) vẽ hồi chiêu.
func get_bar_entries() -> Array[SkillInstance]:
	var out: Array[SkillInstance] = [basic]
	out.append_array(equipped)
	return out

func is_aiming() -> bool:
	return _aiming_slot != -1

func get_aiming_skill() -> SkillData:
	if _aiming_slot == -1 or equipped[_aiming_slot] == null:
		return null
	return equipped[_aiming_slot].data

func cancel_aim() -> void:
	if _aiming_slot != -1:
		_end_aim(false)
	
## Đủ Mana cho cấp hiện tại của skill không (HUD dùng để tô xám ô).
func can_afford(data: SkillData) -> bool:
	var mana := _character.mana
	return mana == null or mana.has_mana(_mana_cost(data))
# =================== Input ===================

func _read_input() -> void:
	if _aiming_slot != -1 and _has_action(cancel_action) and Input.is_action_just_pressed(cancel_action):
		cancel_aim()
		return

	for i in SLOT_COUNT:
		var action := _slot_action(i)
		if equipped[i] and _has_action(action) and Input.is_action_just_pressed(action):
			var inst := equipped[i]
			if inst.on_recast_pressed():
				continue
			if inst.data and inst.data.cast_mode == SkillData.CastMode.INSTANT:
				if _aiming_slot != -1:
					cancel_aim()                      # đang nhắm skill khác thì hủy
				inst.charge_time = 0.0
				_try_execute(inst, _compute_aim(inst.data))
			else:
				_begin_aim(i)

	# Bấm đánh thường lúc đang giữ phím skill: skill nào nhận thì thi triển luôn (vd. đấm bay)
	if _aiming_slot != -1 and not block_basic and _has_action(basic_action) \
			and Input.is_action_just_pressed(basic_action) and equipped[_aiming_slot].on_attack_while_aiming():
		_release_aim()

	if _aiming_slot != -1 and not Input.is_action_pressed(_slot_action(_aiming_slot)):
		_release_aim()

	if not block_basic and _aiming_slot == -1 and basic and basic.data and _has_action(basic_action) \
			and Input.is_action_pressed(basic_action) and can_cast(basic.data) == &"":
		_try_execute(basic, _compute_aim(basic.data))

# =================== Nhắm ===================

func _begin_aim(slot: int) -> void:
	var inst := equipped[slot]
	var reason := can_cast(inst.data)
	if reason != &"":
		cast_failed.emit(inst.data, reason)
		return
	if _aiming_slot != -1:
		_end_aim(false)
	_aiming_slot = slot
	_aim_started_at = _now()
	if _indicator:
		_indicator.show_for(inst.data, get_level(inst.data))
	inst.charge_begin()
	aim_started.emit(inst.data)
	_update_aim()

func _update_aim() -> void:
	var inst := equipped[_aiming_slot]
	if inst == null or not _character.can_use_skills():
		cancel_aim()
		return
	var aim := _compute_aim(inst.data)
	if _indicator:
		var origin := inst.get_aim_origin(aim.dir)
		origin.y = _character.global_position.y
		_indicator.update_aim(origin, aim.dir, aim.target)
	_face(aim.dir)
	var held := _now() - _aim_started_at
	inst.charge_update(held)
	if inst.should_auto_release(held):
		_release_aim()                           # vd. tụ lực đầy: phóng luôn, không chờ thả phím

func _release_aim() -> void:
	var inst := equipped[_aiming_slot]
	var casted := false
	if inst:
		inst.charge_time = _now() - _aim_started_at   # giữ bao lâu: skill tụ lực đọc trong execute()
		casted = _try_execute(inst, _compute_aim(inst.data))
	_end_aim(casted)

func _end_aim(casted: bool) -> void:
	var inst := equipped[_aiming_slot] if _aiming_slot != -1 else null
	_aiming_slot = -1
	if _indicator:
		_indicator.hide_indicator()
	if inst:
		inst.charge_end(casted)
		aim_ended.emit(inst.data, casted)

func _compute_aim(data: SkillData) -> Aim:
	var aim := Aim.new()
	var origin := _character.global_position
	aim.dir = _character.forward()
	aim.target = origin
	var mouse: Variant = _mouse_ground_point()
	if mouse == null:
		return aim
	var m: Vector3 = mouse
	# Hướng bắn: theo quái dưới chuột / mặt phẳng ngang thân (xem _mouse_aim_point)
	var aim_p: Variant = _mouse_aim_point()
	var to_aim := ((aim_p if aim_p != null else m) as Vector3) - origin
	to_aim.y = 0.0
	if to_aim.length() > 0.1:
		aim.dir = to_aim.normalized()
	# Điểm rơi / tầm: vẫn đo trên mặt đất như cũ
	var to := m - origin
	to.y = 0.0
	if data.target_range > 0.0:
		if to.length() > data.target_range:
			# Ngoài tầm: kéo về mép tầm (đo ngang), rồi thả xuống mặt đất ở đó
			var p := origin + to.normalized() * data.target_range
			p.y = maxf(m.y, origin.y)
			aim.target = Ground.snap(_character, p, ground_mask)
		else:
			# Trong tầm: con trỏ đã nằm trên mặt đất thật, chỉ dò sát để bám đúng bề mặt
			aim.target = Ground.snap(_character, m, ground_mask, 0.3)
	return aim

## Điểm trên mặt đất dưới con trỏ.
## 1. Tia từ camera chạm SÀN thật (tầng dưới, bậc thang…) → dùng điểm đó.
## 2. Chạm tường / trần / chỗ cao hơn chân quá aim_max_rise, hoặc không chạm gì
##    → mặt phẳng ngang qua chân nhân vật.
## Lý do: camera nhìn chéo xuống, điểm chạm càng cao thì càng lệch về phía camera khi chiếu
## xuống mặt ngang → bấm ngang 90° vào tường lại ra hướng ~45° / 135°.
func _mouse_ground_point() -> Variant:
	if aim_point_override != null:
		return aim_point_override
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return null
	var mp := get_viewport().get_mouse_position()
	var from := cam.project_ray_origin(mp)
	var dir := cam.project_ray_normal(mp)
	var feet_y := _character.global_position.y
	var hit: Variant = Ground.ray_floor(
		_character, from, from + dir * aim_ray_length, ground_mask, min_ground_normal_y
	)
	if hit != null and (hit as Vector3).y - feet_y <= aim_max_rise:
		return hit
	var plane := Plane(Vector3.UP, feet_y)
	return plane.intersects_ray(from, dir)

## Điểm dùng để tính HƯỚNG bắn (không dùng cho điểm rơi skill vùng).
## Quái bay / hình quái cao hơn mặt đất: chiếu xuống sàn sẽ ra điểm phía SAU quái
## (camera nhìn chéo) → đạn lệch lên trên màn hình. Nên:
## 1. Con trỏ trên hình quái → ngắm vào chân quái đó.
## 2. Không thì chiếu lên mặt phẳng cao aim_dir_height so với chân.
func _mouse_aim_point() -> Variant:
	if aim_point_override != null:
		return aim_point_override
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return null
	var mp := get_viewport().get_mouse_position()
	var from := cam.project_ray_origin(mp)
	var dir := cam.project_ray_normal(mp)
	if aim_snap_to_enemy:
		var enemy := _enemy_under_mouse(from, dir)
		if enemy:
			return enemy.global_position
	var plane := Plane(Vector3.UP, _character.global_position.y + aim_dir_height)
	var p: Variant = plane.intersects_ray(from, dir)
	return p if p != null else _mouse_ground_point()

## Tia chuột chạm HurtArea của quái còn sống → trả về quái đó.
func _enemy_under_mouse(from: Vector3, dir: Vector3) -> EnemyCharacter:
	var q := PhysicsRayQueryParameters3D.create(from, from + dir * aim_ray_length, enemy_hurt_mask)
	q.collide_with_areas = true
	q.collide_with_bodies = false
	var space := _character.get_world_3d().direct_space_state
	var excludes: Array[RID] = []
	for _i in 4:  # bỏ qua hurt area của chính player / quái đã chết, thử tiếp
		q.exclude = excludes
		var hit := space.intersect_ray(q)
		if hit.is_empty():
			return null
		var hurt := hit.collider as HurtArea3D
		var enemy := _find_enemy(hit.collider)
		if enemy and not (hurt and hurt.health and hurt.health.is_dead):
			return enemy
		excludes.append(hit.rid)
	return null

func _find_enemy(n: Node) -> EnemyCharacter:
	while n:
		if n is EnemyCharacter:
			return n
		n = n.get_parent()
	return null

## Hướng ngang từ from tới con trỏ, cho skill vận cần ngắm lại liên tục (vd. Phóng Hỏa).
## Vector3.ZERO nếu không xác định được.
func get_mouse_aim_dir(from: Vector3) -> Vector3:
	var p: Variant = _mouse_aim_point()
	if p == null:
		return Vector3.ZERO
	var to: Vector3 = (p as Vector3) - from
	to.y = 0.0
	return to.normalized() if to.length() > 0.1 else Vector3.ZERO

func _face(dir: Vector3) -> void:
	var origin := _character.global_position
	_character.change_direction(BaseCharacter.direction_to(origin, origin + dir))

# =================== Thi triển ===================

func _try_execute(inst: SkillInstance, aim: Aim) -> bool:
	if inst == null or inst.data == null:
		return false
	var data := inst.data
	var reason := can_cast(data)
	if reason != &"":
		cast_failed.emit(data, reason)
		return false

	var level := get_level(data)
	if _character.mana:
		_character.mana.spend(inst.get_mana_cost(level))   # hỏi trước execute (combo đổi giá)
	_face(aim.dir)

	inst.execute(level, aim.dir, aim.target)

	if inst.starts_cooldown_on_cast():
		var cd := data.get_cooldown(level) * _cooldown_scale(data.id) + inst.get_cooldown_delay()
		if cd > 0.0:
			_cooldowns[data.id] = cd
			_cooldown_totals[data.id] = cd
	if data.cast_lock > 0.0:
		_character.lock_movement(data.cast_lock)
	skill_cast.emit(data, level)
	EventBus.skill_cast.emit(_character, data.id)
	return true

# =================== Nội bộ ===================

func _create_from_scene(scene: PackedScene, p_data: SkillData = null) -> SkillInstance:
	if scene == null:
		return null
	var inst := scene.instantiate() as SkillInstance
	if inst == null:
		push_warning("SkillCaster: gốc scene không phải SkillInstance")
		return null
	inst.setup(_character, p_data)
	add_child(inst)                              # _ready() của inst nạp data từ SkillDB nếu chưa có
	return inst

func _create_from_id(id: StringName) -> SkillInstance:
	var data := SkillDB.get_skill(id)
	if data == null or data.scene == null:
		push_warning("SkillCaster: skill '%s' không có scene" % id)
		return null
	var inst := _create_from_scene(data.scene)
	if inst and inst.skill_id != id:
		push_warning("SkillCaster: scene của '%s' đang ghi skill_id '%s'" % [id, inst.skill_id])
	return inst

## Đòn nền hồi theo tốc độ đánh, skill hồi theo chỉ số giảm hồi chiêu.
func _cooldown_scale(id: StringName) -> float:
	if _character.stats == null:
		return 1.0
	if basic and basic.skill_id == id:
		return 1.0 / maxf(_character.stats.get_value(Constants.Stat.ATTACK_SPEED), 0.1)
	return maxf(_character.stats.get_value(Constants.Stat.COOLDOWN), MIN_COOLDOWN_SCALE)

func _tick_cooldowns(delta: float) -> void:
	for id in _cooldowns.keys():
		_cooldowns[id] -= delta
		if _cooldowns[id] <= 0.0:
			_cooldowns.erase(id)
			_cooldown_totals.erase(id)

func _all_instances() -> Array[SkillInstance]:
	var out: Array[SkillInstance] = []
	if basic:
		out.append(basic)
	for inst in equipped:
		if inst:
			out.append(inst)
	for inst in _others.values():
		out.append(inst)
	return out

func _find_instance(id: StringName) -> SkillInstance:
	for inst in _all_instances():
		if inst.skill_id == id:
			return inst
	return null

func _slot_of(id: StringName) -> int:
	for i in SLOT_COUNT:
		if equipped[i] and equipped[i].skill_id == id:
			return i
	return -1

func _make_aim(dir: Vector3, target: Vector3) -> Aim:
	var aim := Aim.new()
	aim.dir = dir.normalized()
	aim.target = target
	return aim

func _now() -> float:
	return Time.get_ticks_msec() / 1000.0

func _slot_action(index: int) -> StringName:
	return slot_actions[index] if index < slot_actions.size() else &""

func _has_action(action: StringName) -> bool:
	return action != &"" and InputMap.has_action(action)
