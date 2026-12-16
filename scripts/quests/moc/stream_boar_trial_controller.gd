class_name StreamBoarTrialController
extends Node3D

## Điều phối thử thách đàn Lợn rừng hóa dữ quanh khe suối (MQ-MOC-06A):
## - Có thể thả trực tiếp các con `boar.tscn` làm node con của node này trong wood.tscn
##   (giống EnemyGroup) để kéo thả vị trí trực tiếp trên 3D Viewport, hoặc dùng mảng `spawn_points`.
## - Đàn Lợn rừng CHỈ xuất hiện khi đã nhận thử thách từ Người giữ lễ trong hang (moc.cave.boars_trial_active = true).
## - Nếu lưu/tải hoặc vào ra hang giữa chừng: chỉ giữ/sinh đúng số con còn thiếu (target_count - killed).
## - Mỗi con bị hạ cộng +1 vào counter "moc.cave.boars_killed"; đạt đủ sẽ bật "moc.cave.boars_cleared"
##   và hiện thông báo nhắc quay lại hang gặp Người giữ lễ.

@export var boar_scene: PackedScene
@export var spawn_points: Array[Node3D] = []
## Số lượng mục tiêu (để <= 0 sẽ tự lấy theo số Lợn rừng đặt sẵn làm node con).
@export var target_count: int = 5
@export var trial_active_flag: String = "moc.cave.boars_trial_active"
@export var progress_counter: String = "moc.cave.boars_killed"
@export var cleared_flag: String = "moc.cave.boars_cleared"
@export var quest_done_flag: String = "quest.mq_moc_06a.done"

var _slot_defs: Array[Dictionary] = []
var _alive: Array[EnemyCharacter] = []
var _spawned: bool = false


func _ready() -> void:
	# Gom các con Lợn rừng đặt sẵn trong scene (nếu có) thành danh sách slot vị trí & scene.
	var placed_boars: Array[EnemyCharacter] = []
	for child in get_children():
		if child is EnemyCharacter:
			var e := child as EnemyCharacter
			var sc: PackedScene = load(e.scene_file_path) as PackedScene if e.scene_file_path != "" else boar_scene
			_slot_defs.append({
				"pos": e.global_position,
				"rot": e.global_rotation,
				"scene": sc,
			})
			placed_boars.append(e)

	if _slot_defs.is_empty():
		for sp in spawn_points:
			if sp != null:
				_slot_defs.append({
					"pos": sp.global_position,
					"rot": sp.global_rotation,
					"scene": boar_scene,
				})

	if target_count <= 0 and not _slot_defs.is_empty():
		target_count = _slot_defs.size()

	if not EventBus.entity_died.is_connected(_on_entity_died):
		EventBus.entity_died.connect(_on_entity_died)
	if not EventBus.flag_changed.is_connected(_on_flag_changed):
		EventBus.flag_changed.connect(_on_flag_changed)

	# Nếu chưa nhận thử thách hoặc đã xong: ẩn & gỡ ngay các con đặt sẵn để không aggro trước khi nhận nhiệm vụ.
	if not _should_be_active():
		for e in placed_boars:
			_discard_placed(e)
		return

	# Đang trong thử thách khi vừa nạp map: tận dụng ngay các con đặt sẵn (chỉ giữ đúng số còn thiếu).
	var killed: int = int(WorldState.get_flag(progress_counter, 0))
	var remaining: int = maxi(0, target_count - killed)
	if remaining <= 0:
		for e in placed_boars:
			_discard_placed(e)
		if cleared_flag != "":
			WorldState.set_flag(cleared_flag, true)
		return

	if not placed_boars.is_empty():
		_spawned = true
		for i in placed_boars.size():
			var e := placed_boars[i]
			if i < killed or _alive.size() >= remaining:
				_discard_placed(e)
			else:
				e.home_position = e.global_position
				_bind_boar(e)
		# Nếu số con đặt sẵn ít hơn remaining thì sinh bù từ boar_scene
		var extra_idx := placed_boars.size()
		while _alive.size() < remaining:
			_spawn_one(extra_idx)
			extra_idx += 1
	else:
		call_deferred("_try_spawn_remaining")


func _should_be_active() -> bool:
	if quest_done_flag != "" and WorldState.is_set(quest_done_flag):
		return false
	if cleared_flag != "" and WorldState.is_set(cleared_flag):
		return false
	if trial_active_flag != "" and not WorldState.is_set(trial_active_flag):
		return false
	return true


func _discard_placed(e: EnemyCharacter) -> void:
	e.visible = false
	e.set_physics_process(false)
	e.set_process(false)
	e.queue_free()


func _bind_boar(boar: EnemyCharacter) -> void:
	_alive.append(boar)
	if not boar.alerted.is_connected(_on_member_alerted):
		boar.alerted.connect(_on_member_alerted)


func _on_flag_changed(flag: String, value: Variant) -> void:
	if flag == trial_active_flag and bool(value):
		call_deferred("_try_spawn_remaining")


func _try_spawn_remaining() -> void:
	if _spawned or not _should_be_active():
		return

	var killed: int = int(WorldState.get_flag(progress_counter, 0))
	var remaining: int = maxi(0, target_count - killed)
	if remaining <= 0:
		if cleared_flag != "":
			WorldState.set_flag(cleared_flag, true)
		return

	_spawned = true
	for i in remaining:
		_spawn_one(killed + i)


func _spawn_one(slot_index: int) -> void:
	var sc: PackedScene = boar_scene
	var pos: Vector3 = global_position + Vector3(float(slot_index - 2) * 2.4, 0.0, float(slot_index % 2) * 2.0)
	var rot: Vector3 = Vector3.ZERO
	if not _slot_defs.is_empty():
		var def: Dictionary = _slot_defs[slot_index % _slot_defs.size()]
		pos = def["pos"]
		rot = def["rot"]
		if def["scene"] != null:
			sc = def["scene"]
	if sc == null:
		return
	var boar := sc.instantiate() as EnemyCharacter
	if boar == null:
		return
	add_child(boar)
	boar.global_position = pos
	boar.global_rotation = rot
	boar.home_position = pos
	_bind_boar(boar)


func _on_member_alerted(target_node: Node3D) -> void:
	for b in _alive:
		if is_instance_valid(b) and b.global_position.distance_to(target_node.global_position) < 16.0:
			b.alert(target_node)


func _on_entity_died(entity: Node, _killer: Node) -> void:
	if entity == null or entity.is_in_group(Constants.Groups.PLAYER):
		return
	if not _alive.has(entity):
		return
	_alive.erase(entity)
	var killed: int = WorldState.add_counter(progress_counter)
	if killed >= target_count and not WorldState.is_set(cleared_flag):
		WorldState.set_flag(cleared_flag, true)
		EventBus.toast_requested.emit(
			null,
			"Đã đánh đuổi đàn Lợn rừng!",
			"Quay lại hang động bên khe suối báo cáo với Người giữ lễ.",
			"normal"
		)
