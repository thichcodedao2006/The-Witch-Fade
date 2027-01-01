extends Node

const PerfOverlay := preload("res://scripts/debug/perf_overlay.gd")
const FADE_TIME := 0.3
## Web: thời gian tối đa làm nóng shader mỗi lần vào khu. Biên dịch hết ở đó mất hơn 40 giây.
const WEB_PREWARM_BUDGET_MS := 8000
## Cờ WorldState của điểm hồi sinh (lưu cùng save).
const F_CP_AREA := "player.checkpoint.area"
const F_CP_POS := "player.checkpoint.pos"
const F_CP_ID := "player.checkpoint.id"
## Chỗ người chơi được đưa tới gần nhất (dùng khi chưa có checkpoint).
const F_ARRIVAL_AREA := "player.arrival.area"
const F_ARRIVAL_POS := "player.arrival.pos"
## Bật ở cuối thoại opening_arrival: thực thể đi theo người chơi từ đó trở đi.
const F_ENTITY_JOINED := "story.entity_joined"
const COMPANION_SCENE_PATH := "res://scenes/npc/moc/companion.tscn"

var state: Constants.GameState = Constants.GameState.PLAYING
var current_area_path: String = ""
var current_spawn_id: String = ""

var _world: Node3D
## Bản web: nạp map tuần tự và bỏ scene cũ trước, để bộ nhớ không phải chứa hai map cùng lúc.
var _web := OS.has_feature("web")
var _player: Node3D
var _current_area: Node
var _is_changing := false
var _fade_rect: ColorRect
var _fade_tween: Tween
var _respawning := false

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS     # vẫn chạy khi game tạm dừng
	_create_fade_layer()
	add_child(PerfOverlay.new())                # F9: FPS, draw call, VRAM
	_create_distance_sleep()
	if _web:
		MobileWeb.apply()
		if MobileWeb.active():
			MobileMaterials.watch(get_tree())
			MobileAudio.watch(get_tree())
		CutsceneDirector.camera_focus_changed.connect(func(on: bool) -> void: WebGraphics.set_sky(get_tree(), on))
	EventBus.entity_died.connect(_on_entity_died)
	_init_boot_area()

## Quái và NPC ở xa thì ngủ. Không đụng tới ai trong lúc đổi khu, cutscene hay hội thoại.
func _create_distance_sleep() -> void:
	var sleeper := DistanceSleep.new()
	sleeper.process_mode = Node.PROCESS_MODE_PAUSABLE
	sleeper.find_player = func() -> Node3D: return null if _is_changing else _find_player()
	sleeper.keep_all_awake = func() -> bool:
		return CutsceneDirector.is_playing() or CutsceneDirector.is_world_held() or CutsceneDirector.is_player_protected()
	add_child(sleeper)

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

## Về Main Menu (nút trong Settings lúc đang chơi). Không tự lưu: muốn lưu thì gọi SaveManager.save_game() trước.
func return_to_main_menu() -> void:
	if _is_changing:
		return
	_is_changing = true
	set_state(Constants.GameState.LOADING)       # bỏ pause để tween fade chạy
	AudioManager.stop_world_audio(FADE_TIME)     # nhạc / âm môi trường / SFX của map tắt dần cùng màn đen
	await fade_to(1.0, FADE_TIME, Color.BLACK)
	if Dialogic.current_timeline != null:
		Dialogic.end_timeline()
	var err := get_tree().change_scene_to_file(ProjectSettings.get_setting("application/run/main_scene"))
	if err != OK:
		push_error("GameManager.return_to_main_menu: lỗi đổi scene (%d)" % err)
	_player = null
	_world = null
	_current_area = null
	current_area_path = ""
	current_spawn_id = ""
	set_state(Constants.GameState.PLAYING)
	_is_changing = false
	await get_tree().process_frame
	await fade_to(0.0, 0.3)

# ---------- Chuyển khu vực ----------

## Có hiện màn loading khi chuyển khu không. Web nạp khu chậm (vài giây), nên mặc định luôn hiện,
## để màn mờ đen/trắng không đứng yên như máy bị treo. PC nạp nhanh: chỉ hiện khi được yêu cầu.
func wants_loading_screen(options: Dictionary) -> bool:
	return bool(options.get("loading_screen", _web))

func is_changing_area() -> bool:
	return _is_changing

## Chuyển sang scene khu vực mới (hỗ trợ cả chế độ container `_world != null`
## lẫn chế độ scene độc lập `change_scene_to_file` như Wood.tscn <-> beehive_interior.tscn).
## options hỗ trợ:
##   - skip_fade_out (bool): bỏ qua fade đen nếu cutscene trước đó đã tự fade đen xong.
##   - fade_out_time / fade_in_time (float): thời lượng fade.
##   - arrival_walk_speed (float), arrival_walk_duration (float): bước tiếp mượt khi fade sáng.
##   - loading_screen (bool): hiện màn hình loading có thanh tiến độ trong lúc nạp (vd. Chơi tiếp từ menu).
##     Bản web mặc định bật (xem wants_loading_screen).
func change_area(area_path: String, spawn_id: String = "Default", options: Dictionary = {}) -> void:
	if _is_changing or area_path.is_empty():
		return
	if not ResourceLoader.exists(area_path):
		push_error("GameManager.change_area: không tìm thấy scene '%s'" % area_path)
		return
	preload_area(area_path)                      # PC: load ở luồng nền trong lúc fade đen (không chặn khung hình)

	var skip_fade_out: bool = bool(options.get("skip_fade_out", false))
	var fade_out_time: float = float(options.get("fade_out_time", FADE_TIME))
	var fade_in_time: float = float(options.get("fade_in_time", 0.5))
	var fade_color: Color = options.get("fade_color", Color.BLACK)
	var arrival_walk_speed: float = float(options.get("arrival_walk_speed", 0.68))
	var arrival_walk_duration: float = float(options.get("arrival_walk_duration", 1.25))
	var arrival_camera_name: String = String(options.get("arrival_camera", ""))
	var arrival_camera_hold: float = float(options.get("arrival_camera_hold", 0.0))
	var hide_hud_during_transition: bool = bool(options.get("hide_hud", false)) or arrival_camera_name != ""

	_is_changing = true
	if hide_hud_during_transition:
		CutsceneDirector.hide_hud(self)
	set_state(Constants.GameState.LOADING)
	EventBus.area_change_started.emit(area_path)

	var player_snapshot: Dictionary = _capture_player_state()

	set_fade_color(fade_color)
	if not skip_fade_out:
		await fade_to(1.0, fade_out_time)
	else:
		_set_fade_alpha(1.0)
	var loading: LoadingScreen = null
	if wants_loading_screen(options):
		loading = LoadingScreen.new()
		add_child(loading)
		loading.set_status("Đang nạp bản đồ…")

	if _world != null:
		if _current_area:
			_current_area.queue_free()
			await _current_area.tree_exited

		var packed := await _load_area(area_path, loading)
		if packed == null:
			push_error("GameManager.change_area: lỗi load nền '%s', load lại kiểu thường" % area_path)
			packed = load(area_path)
		await _wait_web_shaders(area_path, loading)
		_current_area = packed.instantiate()
		_world.add_child(_current_area)
		if _web:
			WebGraphics.apply(_current_area)
		current_area_path = area_path
		current_spawn_id = spawn_id
		var spawn_marker := _find_spawn_marker(_current_area, spawn_id)
		if options.has("position"):
			spawn_marker = null
			_place_player_at_position(_player, options["position"])
		else:
			_place_player_at_marker(_player, spawn_marker)
		if options.get("full_heal", false):
			heal_player_full(_player)
		if _player != null:
			_record_arrival(_player.global_position)
		_snap_camera_to_player(_current_area, _player)

		await get_tree().physics_frame
		await get_tree().physics_frame
		if loading:
			loading.set_status("Đang chuẩn bị hình ảnh và hiệu ứng…")
			loading.follow_prewarm(0.78, 1.0)
		await ShaderPrewarm.warm_area(_current_area as Node3D,
			_player.global_position if _player else Vector3.ZERO, _prewarm_budget(), not MobileWeb.active())
		if loading:
			await loading.finish()
		await _finish_arrival(
			_current_area, _player, spawn_marker, fade_in_time,
			arrival_walk_speed, arrival_walk_duration, arrival_camera_name, arrival_camera_hold
		)
	else:
		if _web:
			await _unload_current_area()
		var packed := await _load_area(area_path, loading)
		await _wait_web_shaders(area_path, loading)
		var err: Error = _enter_scene(packed, area_path)
		if err != OK:
			push_error("GameManager.change_area: lỗi đổi scene '%s' (%d)" % [area_path, err])
			if _web:
				if hide_hud_during_transition:
					CutsceneDirector.show_hud(self)
				await _fail_to_menu(loading)
				return
			if loading:
				loading.queue_free()
			await fade_to(0.0, fade_in_time)
			set_fade_color(Color.BLACK)
			set_state(Constants.GameState.PLAYING)
			if hide_hud_during_transition:
				CutsceneDirector.show_hud(self)
			_is_changing = false
			return

		await get_tree().process_frame
		while get_tree().current_scene == null:
			await get_tree().process_frame

		_current_area = get_tree().current_scene
		if _web:
			WebGraphics.apply(_current_area)
		current_area_path = area_path
		current_spawn_id = spawn_id
		_player = get_tree().get_first_node_in_group(Constants.Groups.PLAYER) as Node3D

		if _player != null:
			if _player.has_method("set_controls_enabled"):
				_player.set_controls_enabled(false)
			CutsceneDirector.protect_player(self)

		var spawn_marker := _find_spawn_marker(_current_area, spawn_id)
		if options.has("position"):
			spawn_marker = null                   # hồi sinh / load: đứng đúng chỗ, không đi tới WalkTarget
			_place_player_at_position(_player, options["position"])
		else:
			_place_player_at_marker(_player, spawn_marker)
		_ensure_companion(_current_area)
		_snap_companion_to_player(_current_area, _player)
		_snap_camera_to_player(_current_area, _player)

		# Chờ 1 frame vật lý + 1 process_frame để HudBinder bind Player và shader cập nhật vị trí mới
		await get_tree().physics_frame
		await get_tree().process_frame

		if not options.get("fresh_player", false):
			_restore_player_state(_player, player_snapshot)
		if options.get("full_heal", false):
			heal_player_full(_player)
		if _player != null:
			_record_arrival(_player.global_position)
		_snap_camera_to_player(_current_area, _player)

		if _player != null:
			if loading:
				loading.set_status("Đang chuẩn bị hình ảnh và hiệu ứng…")
				loading.follow_prewarm(0.78, 1.0)
			await ShaderPrewarm.warm_area(_current_area as Node3D, _player.global_position, _prewarm_budget(), not MobileWeb.active())
		if loading:
			await loading.finish()                   # đầy thanh rồi mờ đi, bên dưới vẫn là màn đen

		await _finish_arrival(
			_current_area, _player, spawn_marker, fade_in_time,
			arrival_walk_speed, arrival_walk_duration, arrival_camera_name, arrival_camera_hold
		)

		if _player != null and is_instance_valid(_player) and _player.has_method("set_controls_enabled"):
			_player.set_controls_enabled(true)
		CutsceneDirector.unprotect_player(self)

	set_fade_color(Color.BLACK)
	set_state(Constants.GameState.PLAYING)
	if hide_hud_during_transition:
		CutsceneDirector.show_hud(self)
	EventBus.area_change_finished.emit(area_path)
	_is_changing = false

## Load trước một khu ở luồng nền. Trên web không làm gì: ở đó map được nạp tuần tự (AreaLoader).
func preload_area(area_path: String) -> void:
	if not _web and ResourceLoader.exists(area_path) \
			and ResourceLoader.load_threaded_get_status(area_path) == ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
		ResourceLoader.load_threaded_request(area_path)

## Main Menu → khu đầu tiên. Màn đen của GameManager (layer 100) che suốt lúc đổi scene + làm nóng shader.
func start_game(area_path: String) -> void:
	if _is_changing or not ResourceLoader.exists(area_path):
		return
	_is_changing = true
	var t0 := Time.get_ticks_msec()
	print("[start_game] bắt đầu")
	set_state(Constants.GameState.LOADING)
	set_fade_color(Color.BLACK)
	_set_fade_alpha(1.0)
	# Màn hình loading (layer 110, trên màn đen) cho người chơi thấy đang nạp tới đâu.
	var loading := LoadingScreen.new()
	add_child(loading)
	loading.set_status("Đang nạp bản đồ…")
	if _web:
		await _unload_current_area()
	var packed := await _load_area(area_path, loading)
	print("[start_game] nạp map xong: %d ms" % (Time.get_ticks_msec() - t0))
	await _wait_web_shaders(area_path, loading)
	print("[start_game] chờ dịch shader xong: %d ms" % (Time.get_ticks_msec() - t0))
	var err: Error = _enter_scene(packed, area_path)
	if err != OK:
		push_error("GameManager.start_game: lỗi đổi scene '%s' (%d)" % [area_path, err])
		if _web:
			await _fail_to_menu(loading)
			return
		loading.queue_free()
		set_state(Constants.GameState.PLAYING)
		_is_changing = false
		await fade_to(0.0, 0.3)
		return

	await get_tree().process_frame
	while get_tree().current_scene == null:
		await get_tree().process_frame

	_current_area = get_tree().current_scene
	if _web:
		WebGraphics.apply(_current_area)
	print("[start_game] đổi scene xong: %d ms" % (Time.get_ticks_msec() - t0))
	current_area_path = area_path
	current_spawn_id = "Default"
	_player = get_tree().get_first_node_in_group(Constants.Groups.PLAYER) as Node3D
	if _player != null:
		if _player.has_method("set_controls_enabled"):
			_player.set_controls_enabled(false)
		CutsceneDirector.protect_player(self)
		_record_arrival(_player.global_position)
		_snap_camera_to_player(_current_area, _player)

	loading.set_progress(0.78)
	await get_tree().physics_frame
	await get_tree().process_frame
	if _player != null:
		loading.set_status("Đang chuẩn bị hình ảnh và hiệu ứng…")
		loading.follow_prewarm(0.78, 1.0)
		await ShaderPrewarm.warm_area(_current_area as Node3D, _player.global_position, _prewarm_budget(), not MobileWeb.active())
		print("[start_game] làm nóng shader xong: %d ms" % (Time.get_ticks_msec() - t0))
		if is_instance_valid(_player) and _player.has_method("set_controls_enabled"):
			_player.set_controls_enabled(true)   # bật TRƯỚC khi cutscene chạy để cutscene khóa lại được
		CutsceneDirector.unprotect_player(self)

	await loading.finish()                       # đầy thanh rồi mờ đi, bên dưới vẫn là màn đen
	set_state(Constants.GameState.PLAYING)
	_is_changing = false
	# Cutscene mở đầu đang chờ _is_changing = false rồi mới chiếu, nó tự fade bằng bước FadeIn.
	await get_tree().process_frame
	await get_tree().process_frame
	if not CutsceneDirector.is_playing():
		await fade_to(0.0, 0.6)

## Nạp scene khu vực, cập nhật màn hình loading (0..70% = nạp map) rồi báo sang bước dựng khu. Lỗi thì trả null.
func _load_area(path: String, loading: LoadingScreen) -> PackedScene:
	var packed := await AreaLoader.load_scene(get_tree(), path, _web, func(p: float) -> void:
		if loading:
			loading.set_progress(0.7 * p))
	if loading:
		loading.set_progress(0.75)
		loading.set_status("Đang dựng khu vực…")
		await get_tree().process_frame           # cho chữ mới kịp hiện trước khi đổi scene (khung này hơi khựng)
	return packed

## Web: lần đầu vào game, chờ trình duyệt dịch xong gói shader dịch trước rồi mới đưa map vào cây (WebShaderWait).
## Lúc này chỉ màn hình nạp được vẽ, nên Godot không xin shader nào của map chen ngang. Gói đã xong thì không chờ.
func _wait_web_shaders(area_path: String, loading: LoadingScreen) -> void:
	if not _web:
		return
	WebShaderWait.js_enter(area_path)
	if WebShaderWait.js_progress() >= 1.0:
		return
	await WebShaderWait.wait(get_tree(), WebShaderWait.js_progress, func(p: float) -> void:
		if loading:
			loading.set_status("Đang chuẩn bị đồ họa… %d%%" % int(p * 100.0)))

## Đổi sang scene vừa nạp. Trên PC, nạp nền hỏng thì thử lại kiểu thường.
func _enter_scene(packed: PackedScene, path: String) -> Error:
	if packed:
		return get_tree().change_scene_to_packed(packed)
	return ERR_CANT_OPEN if _web else get_tree().change_scene_to_file(path)

## Web: gỡ scene đang có (khu cũ hoặc menu) và chờ nó được giải phóng thật, rồi mới nạp khu mới.
func _unload_current_area() -> void:
	_current_area = null
	_player = null
	get_tree().unload_current_scene()
	await get_tree().process_frame
	await get_tree().process_frame

## Web: scene cũ đã bỏ mà khu mới nạp không được thì về menu kèm một dòng báo lỗi, không để kẹt ở màn đen.
func _fail_to_menu(loading: LoadingScreen) -> void:
	if loading:
		loading.queue_free()
	_is_changing = false
	_show_error_line("Không nạp được khu vực. Hãy thử vào lại từ menu.")
	await return_to_main_menu()

## Một dòng chữ ở cạnh dưới màn hình, nằm trên cả màn đen, tự tắt sau vài giây.
func _show_error_line(text: String) -> void:
	var layer := CanvasLayer.new()
	layer.layer = 115                            # trên màn đen (100) và màn loading (110)
	layer.process_mode = Node.PROCESS_MODE_ALWAYS
	var label := Label.new()
	label.name = "ErrorLine"
	label.text = text
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	label.offset_top = -28.0
	label.offset_bottom = -8.0
	label.add_theme_color_override("font_color", Color("#FFE7B0"))
	label.add_theme_color_override("font_outline_color", Color.BLACK)
	label.add_theme_constant_override("outline_size", 4)
	layer.add_child(label)
	add_child(layer)
	get_tree().create_timer(8.0).timeout.connect(layer.queue_free)

func _prewarm_budget() -> int:
	return WEB_PREWARM_BUDGET_MS if _web else 0


func _finish_arrival(
	scene_root: Node,
	player: Node3D,
	spawn_marker: Node3D,
	fade_in_time: float,
	walk_speed_scale: float,
	walk_duration: float,
	arrival_camera_name: String = "",
	arrival_camera_hold: float = 0.0
) -> void:
	var arrival_pcam: PhantomCamera3D = null
	if arrival_camera_name != "" and scene_root != null:
		arrival_pcam = scene_root.find_child(arrival_camera_name, true, false) as PhantomCamera3D
		if arrival_pcam != null:
			arrival_pcam.priority = CutsceneDirector.CUTSCENE_PRIORITY
			var cam3d := scene_root.get_node_or_null("GameCamera/Camera3D") as Camera3D
			if cam3d != null:
				cam3d.global_transform = arrival_pcam.global_transform
				if cam3d.has_method("reset_physics_interpolation"):
					cam3d.reset_physics_interpolation()
			await get_tree().process_frame

	var walk_target := spawn_marker.get_node_or_null("WalkTarget") as Node3D if spawn_marker != null else null
	if walk_target != null and player != null and is_instance_valid(player) and player.has_method("walk_to_point"):
		# Vừa fade sáng màn hình vừa cho nhân vật bước tiếp vài bước khỏi miệng hang
		_start_fade_tween(0.0, fade_in_time)
		await WalkPath.walk(player, walk_target, walk_speed_scale, walk_duration)
		if _fade_rect.modulate.a > 0.01:
			await fade_to(0.0, 0.15)
	else:
		await fade_to(0.0, fade_in_time)

	if arrival_pcam != null and is_instance_valid(arrival_pcam):
		if arrival_camera_hold > 0.0:
			await get_tree().create_timer(arrival_camera_hold).timeout
		arrival_pcam.priority = 0
		await get_tree().process_frame
		var player_pcam := scene_root.get_node_or_null("GameCamera/PlayerPCamera") as PhantomCamera3D if scene_root != null else null
		var return_time := player_pcam.get_tween_duration() if player_pcam != null else 0.6
		if return_time > 0.0:
			await get_tree().create_timer(return_time).timeout


func _find_spawn_marker(scene_root: Node, spawn_id: String) -> Node3D:
	if scene_root == null:
		return null
	var marker := scene_root.get_node_or_null("SpawnPoints/" + spawn_id) as Node3D
	if marker != null:
		return marker
	var nested_marker := scene_root.find_child(spawn_id, true, false) as Marker3D
	if nested_marker != null and nested_marker.get_parent() != null and nested_marker.get_parent().name == "SpawnPoints":
		return nested_marker
	if spawn_id == "FromBeehive":
		marker = scene_root.get_node_or_null("BeehiveMound/ExitSpawnPoint") as Node3D
		if marker == null:
			var beehive := scene_root.find_child("BeehiveMound", true, false)
			if beehive != null:
				marker = beehive.get_node_or_null("ExitSpawnPoint") as Node3D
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

func _place_player_at_position(player: Node3D, pos: Vector3) -> void:
	if player == null:
		return
	player.global_position = pos
	if player is CharacterBody3D:
		(player as CharacterBody3D).velocity = Vector3.ZERO
	if player.has_method("reset_physics_interpolation"):
		player.reset_physics_interpolation()

## Đưa người chơi tới chỗ khác trong CÙNG khu (gọi dưới màn đen): thực thể và camera nhảy theo ngay.
func teleport_player(pos: Vector3) -> void:
	var player := _find_player()
	var scene := get_tree().current_scene
	_place_player_at_position(player, pos)
	_snap_companion_to_player(scene, player)
	_snap_camera_to_player(scene, player)

## Khu vừa nạp chưa có thực thể (cutscene mở đầu đã xem nên không chiếu lại) → tạo lại.
func _ensure_companion(scene_root: Node) -> void:
	if scene_root == null or not WorldState.is_set(F_ENTITY_JOINED):
		return
	if scene_root.get_node_or_null("Companion") != null:
		return
	var packed := load(COMPANION_SCENE_PATH) as PackedScene
	if packed == null:
		return
	var c := packed.instantiate() as Node3D
	c.name = "Companion"          # _snap_companion_to_player tìm theo tên này
	scene_root.add_child(c)       # Companion._ready tự tìm Player + điểm neo CompanionAnchor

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
	var equipment := p.get_node_or_null("EquipmentComponent") as EquipmentComponent
	if equipment != null:
		snap["equipment"] = equipment.get_save_data()
	var caster := p.get_node_or_null("SkillCaster") as SkillCaster
	if caster != null:
		var loadout: Array[StringName] = []
		for inst in caster.equipped:
			if inst != null and inst.data != null:
				loadout.append(inst.data.id)
			else:
				loadout.append(&"")
		snap["loadout"] = loadout
		if caster.basic != null:
			snap["basic"] = caster.basic.skill_id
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

	# Sau túi đồ (equip cần món đồ có trong túi). Mặc lại trước khi đặt máu để max_hp đã gồm chỉ số đồ.
	var equipment := player.get_node_or_null("EquipmentComponent") as EquipmentComponent
	if equipment != null and snap.has("equipment"):
		var eq_data: Dictionary = snap["equipment"]
		equipment.load_save_data(eq_data)

	var caster := player.get_node_or_null("SkillCaster") as SkillCaster
	if caster != null and snap.has("basic"):
		caster.set_basic(StringName(snap["basic"]))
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

# ---------- Điểm hồi sinh ----------

## Mở game thẳng vào một khu (main scene = wood.tscn, chưa qua change_area):
## ghi nhận khu hiện tại và lấy chỗ đứng ban đầu của Player làm điểm hồi sinh mặc định.
func _init_boot_area() -> void:
	await get_tree().process_frame
	if current_area_path != "":
		return
	var scene := get_tree().current_scene
	if scene == null:
		return
	_player = get_tree().get_first_node_in_group(Constants.Groups.PLAYER) as Node3D
	if _player == null:
		return                                   # đang ở Main Menu, chưa phải khu chơi
	current_area_path = scene.scene_file_path
	current_spawn_id = "Default"
	if not WorldState.get_flag(F_ARRIVAL_AREA, "") == current_area_path:
		_record_arrival(_player.global_position)

func _record_arrival(pos: Vector3) -> void:
	WorldState.set_flag(F_ARRIVAL_AREA, current_area_path)
	WorldState.set_flag(F_ARRIVAL_POS, [pos.x, pos.y, pos.z])

## RestPoint gọi: điểm hồi sinh = pos trong khu vực hiện tại.
func set_checkpoint(id: String, pos: Vector3) -> void:
	WorldState.set_flag(F_CP_ID, id)
	WorldState.set_flag(F_CP_AREA, current_area_path)
	WorldState.set_flag(F_CP_POS, [pos.x, pos.y, pos.z])

## Nơi hồi sinh / tiếp tục chơi: checkpoint đã nghỉ, chưa có thì chỗ được đưa tới gần nhất.
## Trả về { area, spawn, options } để truyền thẳng vào change_area().
func get_respawn_target() -> Dictionary:
	var area := String(WorldState.get_flag(F_CP_AREA, ""))
	var pos: Variant = _to_vec3(WorldState.get_flag(F_CP_POS, null))
	if area == "" or not ResourceLoader.exists(area) or pos == null:
		area = String(WorldState.get_flag(F_ARRIVAL_AREA, current_area_path))
		pos = _to_vec3(WorldState.get_flag(F_ARRIVAL_POS, null))
	var options := {}
	if pos != null:
		options["position"] = pos
	return { "area": MocLinhRegion.resolve_area(area, pos), "spawn": "Default", "options": options }

func _to_vec3(v: Variant) -> Variant:
	if v is Array and (v as Array).size() >= 3:
		return Vector3(float(v[0]), float(v[1]), float(v[2]))
	return null

# ---------- Hồi sinh ----------

func _on_entity_died(entity: Node, _killer: Node) -> void:
	if entity.is_in_group(Constants.Groups.PLAYER):
		respawn_player()
	elif entity is EnemyCharacter and (entity as EnemyCharacter).data:
		_grant_drops(entity)

func _grant_drops(enemy: EnemyCharacter) -> void:
	var inv := ItemInventory.of_player(get_tree())
	if inv == null:
		return
	for d in enemy.data.drops:
		var item := ItemDB.get_item(d.item_id)
		if item == null or randf() >= d.chance:
			continue
		if item.max_stack == 1 and inv.has(d.item_id):     # bản thiết kế: chỉ cần một
			continue
		inv.add(d.item_id, d.amount)
		ItemFlyVfx.collect(enemy.get_parent(), d.item_id, enemy.global_position + Vector3.UP, inv.get_parent() as Node3D)

## Player chìm hẳn (state Dead phát entity_died) → nạp lại khu của điểm hồi sinh, hồi đầy.
## Nạp lại khu vực nên nhóm quái QUEST chưa xong tự hiện đủ, quái thường cũng có lại.
func respawn_player() -> void:
	if _respawning:
		return
	_respawning = true	
	var t := get_respawn_target()
	var options: Dictionary = t.options
	options["full_heal"] = true
	await change_area(t.area, t.spawn, options)
	_respawning = false

func heal_player_full(player: Node3D = null) -> void:
	var p := player if player != null else _find_player()
	if p == null:
		return
	var health := p.get_node_or_null("HealthComponent") as HealthComponent
	if health:
		health.reset()
	var mana := p.get_node_or_null("ManaComponent") as ManaComponent
	if mana:
		mana.restore(mana.max_mana)
	var stamina := p.get_node_or_null("StaminaComponent") as StaminaComponent
	if stamina:
		stamina.restore(stamina.max_stamina)

func _find_player() -> Node3D:
	if _player != null and is_instance_valid(_player):
		return _player
	return get_tree().get_first_node_in_group(Constants.Groups.PLAYER) as Node3D

# ---------- Dữ liệu Player trong save ----------

## Máu và 4 ô skill. Mana / stamina không lưu: chơi tiếp là đầy.
func get_player_save_data() -> Dictionary:
	var p := _find_player()
	if p == null:
		return {}
	var out := {}
	var health := p.get_node_or_null("HealthComponent") as HealthComponent
	if health:
		out["hp"] = health.current
	var caster := p.get_node_or_null("SkillCaster") as SkillCaster
	if caster:
		var loadout: Array = []
		for inst in caster.equipped:
			loadout.append(String(inst.data.id) if inst != null and inst.data != null else "")
		out["loadout"] = loadout
		if caster.basic != null:
			out["basic"] = String(caster.basic.skill_id)
	return out

## Gọi SAU khi các node saveable đã load (SkillInventory phải có skill thì mới equip được).
func apply_player_save_data(d: Dictionary) -> void:
	var p := _find_player()
	if p == null:
		return
	var caster := p.get_node_or_null("SkillCaster") as SkillCaster
	if caster and d.has("basic") and String(d["basic"]) != "":
		caster.set_basic(StringName(d["basic"]))
	if caster and d.has("loadout"):
		var loadout: Array = d["loadout"]
		for i in mini(loadout.size(), caster.equipped.size()):
			var wanted := StringName(loadout[i])
			var cur: SkillInstance = caster.equipped[i]
			var cur_id: StringName = cur.data.id if cur != null and cur.data != null else &""
			if wanted == cur_id:
				continue
			if wanted == &"":
				caster.unequip(i)
			else:
				caster.equip(i, wanted)
	var health := p.get_node_or_null("HealthComponent") as HealthComponent
	if health and d.has("hp"):
		health.is_dead = false
		health.current = clampf(float(d["hp"]), 1.0, health.max_health)
		health.health_changed.emit(health.current, health.max_health)
	var mana := p.get_node_or_null("ManaComponent") as ManaComponent
	if mana:
		mana.restore(mana.max_mana)
	var stamina := p.get_node_or_null("StaminaComponent") as StaminaComponent
	if stamina:
		stamina.restore(stamina.max_stamina)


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


func set_fade_color(color: Color) -> void:
	if _fade_rect != null:
		_fade_rect.color = Color(color.r, color.g, color.b, 1.0)


func fade_to(alpha: float, duration: float = FADE_TIME, color: Variant = null) -> void:
	if color is Color:
		set_fade_color(color)
	var tw := _start_fade_tween(alpha, duration)
	await tw.finished


func _fade_to(alpha: float) -> void:
	await fade_to(alpha, FADE_TIME)
	
## Đặt độ đen ngay lập tức, không tween. Dùng cho khung hình đầu của màn mở đầu.
func set_fade_alpha(alpha: float) -> void:
	_set_fade_alpha(alpha)
	
# ---------- Debug ----------
func _unhandled_key_input(e: InputEvent) -> void:
	if not OS.is_debug_build():                 # bản phát hành: tắt phím gian lận F1–F9
		return
	if not (e is InputEventKey and e.pressed):
		return
	match (e as InputEventKey).keycode:
		KEY_F1: WorldState.set_flag("moc.gate.reached", true)        # tới cổng → quest tự nhận
		KEY_F2: WorldState.add_counter("moc.gate.killed")            # giả lập 1 con Ong chết
		KEY_F3: WorldState.set_flag("moc.gate.cleared", true)        # giả lập dọn sạch nhóm
		KEY_F4: QuestManager.set_objective_flag(&"mq_moc_01", 1)     # giả lập nói chuyện xong
		KEY_F5: SaveManager.save_game()                               # lưu nhanh
		KEY_F6: _debug_finish_quest(&"mq_moc_06")                     # xong MQ-MOC-06: Chủ thành cho vào rừng
		KEY_F9: SaveManager.load_game()                               # tải lại save


## Debug: hoàn thành ngay một quest (tự nhận nếu chưa nhận, đánh dấu mọi mục tiêu rồi trả).
## Riêng MQ-MOC-06 bật thêm các cờ cốt truyện giống MocCastleQuickStart (đã vào thành, mở Rừng Mộc Linh).
func _debug_finish_quest(id: StringName) -> void:
	var quest := QuestDB.get_quest(id)
	if quest == null:
		push_warning("Debug: không có quest %s" % id)
		return
	if not QuestManager.is_done(id):
		if not QuestManager.is_active(id):
			QuestManager.start(id)
		for i in quest.objectives.size():
			QuestManager.set_objective_flag(id, i, true)
		if not QuestManager.complete(id):
			# Không trả được theo đường thường (chưa đủ điều kiện nhận...) → đặt cờ trực tiếp
			WorldState.set_flag("quest.%s.active" % id, false)
			WorldState.set_flag("quest.%s.done" % id, true)
	if id == &"mq_moc_06":
		WorldState.set_flag("moc.castle.entered", true)
		WorldState.set_flag("moc.lord.servant_left", true)
		WorldState.set_flag("moc.forest2.unlocked", true)
	print("[Debug] Đã hoàn thành quest %s" % id)
