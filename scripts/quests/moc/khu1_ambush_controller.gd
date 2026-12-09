class_name Khu1AmbushController
extends Node3D

## Quản lý đợt bầy ong phục kích Tầng 1 (kích hoạt sau cutscene Xe đẩy hàng).
## - Spawn đàn ong bay từ các điểm trên cao (rìa Tầng 2) ập xuống Tầng 1 trong cutscene.
## - Nếu người chơi lưu/tải lại map giữa lúc chưa dọn hết đàn phục kích: tự spawn lại tại landing_points.
## - Khi tiêu diệt hết đợt ong: bật cờ cleared_flag và phát 1 đoạn thoại ngắn Entity chỉ lên Tầng 2.

@export var enemy_scene: PackedScene
@export var spawn_points: Array[Node3D] = []
@export var landing_points: Array[Node3D] = []
@export var trigger_flag: String = "moc.khu1.cart_ambush_trigger"
@export var cleared_flag: String = "moc.khu1.t1_ambush_cleared"
@export var progress_counter: String = "moc.khu1.t1_ambush_killed"
@export var cleared_timeline: String = "khu1_t1_ambush_cleared"
@export var fly_duration: float = 0.95
@export var stagger_delay: float = 0.12

var _alive: Array[EnemyCharacter] = []
var _spawned: bool = false


func _ready() -> void:
	EventBus.entity_died.connect(_on_entity_died)
	if WorldState.is_set(cleared_flag):
		return
	# Đã xem cutscene phục kích từ lần trước nhưng chưa dọn hết → spawn lại đàn ong ở điểm đáp
	if WorldState.is_set(trigger_flag):
		call_deferred("_restore_ambush_swarm")


func spawn_ambush_swoop() -> void:
	if _spawned or WorldState.is_set(cleared_flag):
		return
	if enemy_scene == null or landing_points.is_empty():
		push_warning("Khu1AmbushController: thiếu enemy_scene hoặc landing_points")
		return
	_spawned = true
	if progress_counter != "":
		WorldState.set_flag(progress_counter, 0)

	var count := landing_points.size()
	for i in count:
		var land_node := landing_points[i]
		if land_node == null:
			continue
		var start_pos := spawn_points[i].global_position if (i < spawn_points.size() and spawn_points[i] != null) \
			else (land_node.global_position + Vector3(-4.0, 4.5, 4.0))
		var bee := enemy_scene.instantiate() as EnemyCharacter
		if bee == null:
			continue
		add_child(bee)
		bee.global_position = start_pos
		bee.home_position = land_node.global_position
		_bind_bee(bee)
		_swoop_bee(bee, start_pos, land_node.global_position)
		if stagger_delay > 0.0 and i < count - 1:
			await get_tree().create_timer(stagger_delay).timeout
			if not is_inside_tree():
				return

	await get_tree().create_timer(fly_duration + 0.15).timeout
	_alert_all_to_player()


func _restore_ambush_swarm() -> void:
	if _spawned or WorldState.is_set(cleared_flag) or enemy_scene == null:
		return
	_spawned = true
	if progress_counter != "":
		WorldState.set_flag(progress_counter, 0)
	for land_node in landing_points:
		if land_node == null:
			continue
		var bee := enemy_scene.instantiate() as EnemyCharacter
		if bee == null:
			continue
		add_child(bee)
		bee.global_position = land_node.global_position
		bee.home_position = land_node.global_position
		_bind_bee(bee)


func _bind_bee(bee: EnemyCharacter) -> void:
	_alive.append(bee)
	if not bee.alerted.is_connected(_on_member_alerted):
		bee.alerted.connect(_on_member_alerted)


func _swoop_bee(bee: EnemyCharacter, from_pos: Vector3, to_pos: Vector3) -> void:
	if not is_instance_valid(bee):
		return
	var flat_dir := to_pos - from_pos
	flat_dir.y = 0.0
	if flat_dir.length_squared() > 0.0001:
		bee.direction = BaseCharacter.direction_to(from_pos, to_pos, bee.use_8_directions)
	if bee.anim_player != null:
		bee.anim_player.process_mode = Node.PROCESS_MODE_PAUSABLE
		var swoop_anim := bee.resolve_animation("dive", bee.direction)
		if swoop_anim == "":
			swoop_anim = bee.resolve_animation(bee.anim_chase, bee.direction)
		if swoop_anim != "":
			bee.anim_player.play(swoop_anim)
	# Tạo tween trên controller (không bị WorldHold tắt) để ong vẫn bay lao xuống mượt trong cutscene FREEZE.
	var tw := create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_method(
		func(t: float) -> void:
			if not is_instance_valid(bee):
				return
			var p := from_pos.lerp(to_pos, t)
			p.y += sin(t * PI) * 1.15
			bee.global_position = p,
		0.0, 1.0, maxf(fly_duration, 0.2)
	)
	tw.tween_callback(func() -> void:
		if is_instance_valid(bee):
			bee.home_position = to_pos
	)


func _alert_all_to_player() -> void:
	var player := get_tree().get_first_node_in_group(Constants.Groups.PLAYER) as Node3D
	if player == null:
		return
	for b in _alive:
		if is_instance_valid(b):
			b.alert(player)


func _on_member_alerted(new_target: Node3D) -> void:
	for b in _alive:
		if is_instance_valid(b):
			b.alert(new_target)


func _on_entity_died(entity: Node, _killer: Node) -> void:
	if entity.is_in_group(Constants.Groups.PLAYER):
		return
	if not _alive.has(entity):
		return
	_alive.erase(entity)
	if progress_counter != "":
		WorldState.add_counter(progress_counter)
	if _alive.is_empty() and not WorldState.is_set(cleared_flag):
		WorldState.set_flag(cleared_flag, true)
		if cleared_timeline != "":
			_play_cleared_dialog()


func _play_cleared_dialog() -> void:
	await get_tree().create_timer(0.45).timeout
	if not is_inside_tree():
		return
	while DialogManager.is_running() or CutsceneDirector.is_playing():
		await get_tree().process_frame
		if not is_inside_tree():
			return
	DialogManager.start(cleared_timeline)
