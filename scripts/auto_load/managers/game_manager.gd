extends Node

const FADE_TIME := 0.3

var state: Constants.GameState = Constants.GameState.PLAYING
var current_area_path: String = ""
var current_spawn_id: String = ""

var _world: Node3D
var _player: Node3D
var _current_area: Node
var _is_changing := false
var _fade_rect: ColorRect
var _fade_tween: Tween

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS     # vẫn chạy khi game tạm dừng
	_create_fade_layer()

## Main gọi hàm này trong _ready() để GameManager biết World và Player nằm đâu.
func register_main(world: Node3D, player: Node3D) -> void:
	_world = world
	_player = player

# ---------- Trạng thái game ----------

func set_state(new_state: Constants.GameState) -> void:
	if new_state == state:
		return
	var old := state
	state = new_state
	get_tree().paused = new_state in [Constants.GameState.PAUSED, Constants.GameState.MENU]
	EventBus.game_state_changed.emit(old, new_state)

func toggle_pause() -> void:
	if state == Constants.GameState.PLAYING:
		set_state(Constants.GameState.PAUSED)
	elif state == Constants.GameState.PAUSED:
		set_state(Constants.GameState.PLAYING)

# ---------- Chuyển khu vực ----------

func is_changing_area() -> bool:
	return _is_changing

## Chuyển sang scene khu vực mới (hỗ trợ cả chế độ container `_world != null`
## lẫn chế độ scene độc lập `change_scene_to_file` như Wood.tscn <-> beehive_interior.tscn).
## options hỗ trợ:
##   - skip_fade_out (bool): bỏ qua fade đen nếu cutscene trước đó đã tự fade đen xong.
##   - fade_out_time / fade_in_time (float): thời lượng fade.
##   - arrival_walk_speed (float), arrival_walk_duration (float): bước tiếp mượt khi fade sáng.
func change_area(area_path: String, spawn_id: String = "Default", options: Dictionary = {}) -> void:
	if _is_changing or area_path.is_empty():
		return
	if not ResourceLoader.exists(area_path):
		push_error("GameManager.change_area: không tìm thấy scene '%s'" % area_path)
		return

	var skip_fade_out: bool = bool(options.get("skip_fade_out", false))
	var fade_out_time: float = float(options.get("fade_out_time", FADE_TIME))
	var fade_in_time: float = float(options.get("fade_in_time", 0.5))
	var arrival_walk_speed: float = float(options.get("arrival_walk_speed", 0.68))
	var arrival_walk_duration: float = float(options.get("arrival_walk_duration", 1.25))

	_is_changing = true
	set_state(Constants.GameState.LOADING)
	EventBus.area_change_started.emit(area_path)

	var player_snapshot: Dictionary = _capture_player_state()

	if not skip_fade_out:
		await fade_to(1.0, fade_out_time)
	else:
		_set_fade_alpha(1.0)

	if _world != null:
		if _current_area:
			_current_area.queue_free()
			await _current_area.tree_exited

		var packed: PackedScene = load(area_path)
		_current_area = packed.instantiate()
		_world.add_child(_current_area)
		current_area_path = area_path
		current_spawn_id = spawn_id
		var spawn_marker := _find_spawn_marker(_current_area, spawn_id)
		_place_player_at_marker(_player, spawn_marker)
		_snap_camera_to_player(_current_area, _player)

		await get_tree().physics_frame
		await _finish_arrival(_player, spawn_marker, fade_in_time, arrival_walk_speed, arrival_walk_duration)
	else:
		var err: Error = get_tree().change_scene_to_file(area_path)
		if err != OK:
			push_error("GameManager.change_area: lỗi đổi scene '%s' (%d)" % [area_path, err])
			await fade_to(0.0, fade_in_time)
			set_state(Constants.GameState.PLAYING)
			_is_changing = false
			return

		await get_tree().process_frame
		while get_tree().current_scene == null:
			await get_tree().process_frame

		_current_area = get_tree().current_scene
		current_area_path = area_path
		current_spawn_id = spawn_id
		_player = get_tree().get_first_node_in_group(Constants.Groups.PLAYER) as Node3D

		if _player != null:
			if _player.has_method("set_controls_enabled"):
				_player.set_controls_enabled(false)
			CutsceneDirector.protect_player(self)

		var spawn_marker := _find_spawn_marker(_current_area, spawn_id)
		_place_player_at_marker(_player, spawn_marker)
		_snap_companion_to_player(_current_area, _player)
		_snap_camera_to_player(_current_area, _player)

		# Chờ 1 frame vật lý + 1 process_frame để HudBinder bind Player và shader cập nhật vị trí mới
		await get_tree().physics_frame
		await get_tree().process_frame

		_restore_player_state(_player, player_snapshot)
		_snap_camera_to_player(_current_area, _player)

		await _finish_arrival(_player, spawn_marker, fade_in_time, arrival_walk_speed, arrival_walk_duration)

		if _player != null and is_instance_valid(_player) and _player.has_method("set_controls_enabled"):
			_player.set_controls_enabled(true)
		CutsceneDirector.unprotect_player(self)

	set_state(Constants.GameState.PLAYING)
	EventBus.area_change_finished.emit(area_path)
	_is_changing = false


func _finish_arrival(
	player: Node3D,
	spawn_marker: Node3D,
	fade_in_time: float,
	walk_speed_scale: float,
	walk_duration: float
) -> void:
	var walk_target := spawn_marker.get_node_or_null("WalkTarget") as Node3D if spawn_marker != null else null
	if walk_target != null and player != null and is_instance_valid(player) and player.has_method("walk_to_point"):
		# Vừa fade sáng màn hình vừa cho nhân vật bước tiếp vài bước khỏi miệng hang
		_start_fade_tween(0.0, fade_in_time)
		await player.walk_to_point(walk_target.global_position, walk_speed_scale, walk_duration)
		if _fade_rect.modulate.a > 0.01:
			await fade_to(0.0, 0.15)
	else:
		await fade_to(0.0, fade_in_time)


func _find_spawn_marker(scene_root: Node, spawn_id: String) -> Node3D:
	if scene_root == null:
		return null
	var marker := scene_root.get_node_or_null("SpawnPoints/" + spawn_id) as Node3D
	if marker != null:
		return marker
	if spawn_id == "FromBeehive":
		marker = scene_root.get_node_or_null("BeehiveMound/ExitSpawnPoint") as Node3D
		if marker != null:
			return marker
	marker = scene_root.get_node_or_null("SpawnPoints/Default") as Node3D
	if marker == null:
		push_warning("Không tìm thấy spawn '%s' trong %s" % [spawn_id, current_area_path])
	return marker


func _place_player_at_marker(player: Node3D, marker: Node3D) -> void:
	if player == null or marker == null:
		return
	player.global_position = marker.global_position
	if player is CharacterBody3D:
		(player as CharacterBody3D).velocity = Vector3.ZERO
	var walk_target := marker.get_node_or_null("WalkTarget") as Node3D
	if walk_target != null and player is BaseCharacter:
		var bc := player as BaseCharacter
		var face_dir := BaseCharacter.direction_to(marker.global_position, walk_target.global_position, bc.use_8_directions)
		bc.change_direction(face_dir)
	if player.has_method("reset_physics_interpolation"):
		player.reset_physics_interpolation()


func _snap_companion_to_player(scene_root: Node, player: Node3D) -> void:
	if scene_root == null or player == null:
		return
	var companion := scene_root.get_node_or_null("Companion") as Node3D
	if companion == null:
		return
	var anchor := player.get_node_or_null("Direction/CompanionAnchor") as Node3D
	companion.global_position = anchor.global_position if anchor != null else (player.global_position + Vector3(1.1, 2.0, 0.4))
	if companion.has_method("reset_physics_interpolation"):
		companion.reset_physics_interpolation()


func _snap_camera_to_player(scene_root: Node, player: Node3D) -> void:
	if scene_root == null or player == null:
		return
	var pcam := scene_root.get_node_or_null("GameCamera/PlayerPCamera") as PhantomCamera3D
	var cam3d := scene_root.get_node_or_null("GameCamera/Camera3D") as Camera3D
	if pcam != null:
		var target_pos: Vector3 = player.global_position + pcam.follow_offset
		pcam.global_position = target_pos
		pcam.teleport_position()
		if pcam.has_method("reset_physics_interpolation"):
			pcam.reset_physics_interpolation()
		if cam3d != null:
			cam3d.global_position = target_pos
			if cam3d.has_method("reset_physics_interpolation"):
				cam3d.reset_physics_interpolation()


func _capture_player_state() -> Dictionary:
	var p := _player
	if p == null or not is_instance_valid(p):
		p = get_tree().get_first_node_in_group(Constants.Groups.PLAYER) as Node3D
	if p == null or not is_instance_valid(p):
		return {}

	var snap: Dictionary = {}
	var health := p.get_node_or_null("HealthComponent") as HealthComponent
	if health != null:
		snap["hp"] = health.current
		snap["max_hp"] = health.max_health
	var mana := p.get_node_or_null("ManaComponent") as ManaComponent
	if mana != null:
		snap["mana"] = mana.current
		snap["max_mana"] = mana.max_mana
	var stamina := p.get_node_or_null("StaminaComponent") as StaminaComponent
	if stamina != null:
		snap["stamina"] = stamina.current
		snap["max_stamina"] = stamina.max_stamina
	var item_inv := p.get_node_or_null("ItemInventory") as ItemInventory
	if item_inv != null:
		snap["items"] = item_inv.get_save_data()
	var skill_inv := p.get_node_or_null("SkillInventory") as SkillInventory
	if skill_inv != null:
		snap["skills"] = skill_inv.get_save_data()
	var caster := p.get_node_or_null("SkillCaster") as SkillCaster
	if caster != null:
		var loadout: Array[StringName] = []
		for inst in caster.equipped:
			if inst != null and inst.data != null:
				loadout.append(inst.data.id)
			else:
				loadout.append(&"")
		snap["loadout"] = loadout
	return snap


func _restore_player_state(player: Node3D, snap: Dictionary) -> void:
	if player == null or not is_instance_valid(player) or snap.is_empty():
		return

	var item_inv := player.get_node_or_null("ItemInventory") as ItemInventory
	if item_inv != null and snap.has("items"):
		var items_data: Dictionary = snap["items"]
		item_inv.load_save_data(items_data)

	var skill_inv := player.get_node_or_null("SkillInventory") as SkillInventory
	if skill_inv != null and snap.has("skills"):
		var skills_data: Dictionary = snap["skills"]
		skill_inv.load_save_data(skills_data)

	var caster := player.get_node_or_null("SkillCaster") as SkillCaster
	if caster != null and snap.has("loadout"):
		var loadout: Array = snap["loadout"]
		for i in mini(loadout.size(), caster.equipped.size()):
			var wanted_id: StringName = StringName(loadout[i])
			var current_inst: SkillInstance = caster.equipped[i]
			var current_id: StringName = current_inst.data.id if (current_inst != null and current_inst.data != null) else &""
			if wanted_id == current_id:
				continue
			if wanted_id == &"":
				caster.unequip(i)
			else:
				caster.equip(i, wanted_id)

	var health := player.get_node_or_null("HealthComponent") as HealthComponent
	if health != null and snap.has("hp"):
		var max_hp: float = maxf(float(snap.get("max_hp", health.max_health)), 1.0)
		health.max_health = max_hp
		health.is_dead = false
		health.current = clampf(float(snap["hp"]), 1.0, max_hp)
		health.health_changed.emit(health.current, health.max_health)

	var mana := player.get_node_or_null("ManaComponent") as ManaComponent
	if mana != null and snap.has("mana"):
		var max_m: float = maxf(float(snap.get("max_mana", mana.max_mana)), 0.0)
		mana.max_mana = max_m
		mana.current = clampf(float(snap["mana"]), 0.0, max_m)
		mana.mana_changed.emit(mana.current, mana.max_mana)

	var stamina := player.get_node_or_null("StaminaComponent") as StaminaComponent
	if stamina != null and snap.has("stamina"):
		var max_s: float = maxf(float(snap.get("max_stamina", stamina.max_stamina)), 0.0)
		stamina.max_stamina = max_s
		stamina.current = clampf(float(snap["stamina"]), 0.0, max_s)
		stamina.stamina_changed.emit(stamina.current, stamina.max_stamina)


# ---------- Màn mờ ----------

func _create_fade_layer() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 100                            # luôn nằm trên HUD
	add_child(layer)
	_fade_rect = ColorRect.new()
	_fade_rect.color = Color.BLACK
	_fade_rect.modulate.a = 0.0
	_fade_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fade_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(_fade_rect)


func _set_fade_alpha(alpha: float) -> void:
	if _fade_tween != null and _fade_tween.is_running():
		_fade_tween.kill()
	_fade_rect.modulate.a = clampf(alpha, 0.0, 1.0)


func _start_fade_tween(alpha: float, duration: float = FADE_TIME) -> Tween:
	if _fade_tween != null and _fade_tween.is_running():
		_fade_tween.kill()
	_fade_tween = create_tween()
	_fade_tween.tween_property(_fade_rect, "modulate:a", clampf(alpha, 0.0, 1.0), maxf(duration, 0.01))
	return _fade_tween


func fade_to(alpha: float, duration: float = FADE_TIME) -> void:
	var tw := _start_fade_tween(alpha, duration)
	await tw.finished


func _fade_to(alpha: float) -> void:
	await fade_to(alpha, FADE_TIME)
	
## Đặt độ đen ngay lập tức, không tween. Dùng cho khung hình đầu của màn mở đầu.
func set_fade_alpha(alpha: float) -> void:
	_set_fade_alpha(alpha)
	
# ---------- Debug ----------
func _unhandled_key_input(e: InputEvent) -> void:
	if not (e is InputEventKey and e.pressed):
		return
	match (e as InputEventKey).keycode:
		KEY_F1: WorldState.set_flag("moc.gate.reached", true)        # tới cổng → quest tự nhận
		KEY_F2: WorldState.add_counter("moc.gate.killed")            # giả lập 1 con Ong chết
		KEY_F3: WorldState.set_flag("moc.gate.cleared", true)        # giả lập dọn sạch nhóm
		KEY_F4: QuestManager.set_objective_flag(&"mq_moc_01", 1)     # giả lập nói chuyện xong
