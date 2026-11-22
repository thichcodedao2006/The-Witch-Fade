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

func change_area(area_path: String, spawn_id: String = "Default") -> void:
	if _is_changing or _world == null:
		return
	_is_changing = true
	set_state(Constants.GameState.LOADING)
	EventBus.area_change_started.emit(area_path)

	await _fade_to(1.0)

	if _current_area:
		_current_area.queue_free()
		await _current_area.tree_exited

	var packed: PackedScene = load(area_path)
	_current_area = packed.instantiate()
	_world.add_child(_current_area)
	current_area_path = area_path
	current_spawn_id = spawn_id
	_place_player(spawn_id)

	await get_tree().physics_frame              # chờ vật lý cập nhật vị trí mới
	await _fade_to(0.0)

	set_state(Constants.GameState.PLAYING)
	EventBus.area_change_finished.emit(area_path)
	_is_changing = false

func _place_player(spawn_id: String) -> void:
	var marker := _current_area.get_node_or_null("SpawnPoints/" + spawn_id) as Node3D
	if marker == null:
		push_warning("Không tìm thấy spawn '%s' trong %s" % [spawn_id, current_area_path])
		return
	_player.global_position = marker.global_position
	if _player is CharacterBody3D:
		_player.velocity = Vector3.ZERO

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

func _fade_to(alpha: float) -> void:
	var tween := create_tween()
	tween.tween_property(_fade_rect, "modulate:a", alpha, FADE_TIME)
	await tween.finished
	
# ---------- Debug ----------
func _unhandled_key_input(e: InputEvent) -> void:
	if not (e is InputEventKey and e.pressed):
		return
	match (e as InputEventKey).keycode:
		KEY_F1: WorldState.set_flag("moc.gate.reached", true)        # tới cổng → quest tự nhận
		KEY_F2: WorldState.add_counter("moc.gate.killed")            # giả lập 1 con Ong chết
		KEY_F3: WorldState.set_flag("moc.gate.cleared", true)        # giả lập dọn sạch nhóm
		KEY_F4: QuestManager.set_objective_flag(&"mq_moc_01", 1)     # giả lập nói chuyện xong
