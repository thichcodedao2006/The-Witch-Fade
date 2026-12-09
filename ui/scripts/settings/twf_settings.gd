## Cài đặt người chơi (Hình ảnh + Âm thanh), lưu ở user://settings.cfg.
## Lớp tĩnh, không cần Autoload: Main Menu gọi TWFSettings.ensure_loaded(get_tree()) một lần,
## các thiết lập (cửa sổ, V-Sync, FPS, âm lượng, độ sáng) có hiệu lực cho cả phiên chơi.
##
## Âm thanh: tạo (nếu chưa có) các bus "Music", "SFX", "Voice" gửi về "Master".
## AudioStreamPlayer nào muốn chịu thanh trượt tương ứng thì đặt thuộc tính `bus` = "Music" / "SFX" / "Voice".
## Độ sáng: áp vào mọi WorldEnvironment trong cây scene (kể cả scene được nạp sau đó).
class_name TWFSettings

const PATH := "user://settings.cfg"

const WINDOW_MODES := ["Cửa sổ", "Toàn màn hình", "Không viền"]
const RESOLUTIONS := [Vector2i(1280, 720), Vector2i(1600, 900), Vector2i(1920, 1080), Vector2i(2560, 1440)]
const FPS_LIMITS := [30, 60, 120, 144, 0]   # 0 = không giới hạn
const AUDIO_BUSES := {"master": "Master", "music": "Music", "sfx": "SFX", "voice": "Voice"}

const DEFAULTS := {
	"video": {
		"window_mode": 0,
		"resolution": 0,
		"vsync": true,
		"fps_limit": 1,
		"brightness": 1.0,
		"screen_shake": true,
	},
	"audio": {
		"master": 0.8,
		"music": 0.7,
		"sfx": 0.8,
		"voice": 0.9,
		"mute_unfocused": true,
	},
}

static var _data: Dictionary = {}
static var _loaded := false
static var _tree: SceneTree
static var _hooked := false

# ---------------------------------------------------------------- lưu / đọc
static func ensure_loaded(tree: SceneTree) -> void:
	_tree = tree
	if not _loaded:
		load_settings()
		apply_all()
	_hook_tree()

static func load_settings() -> void:
	_data = DEFAULTS.duplicate(true)
	var cfg := ConfigFile.new()
	if cfg.load(PATH) == OK:
		for section in _data.keys():
			for key in (_data[section] as Dictionary).keys():
				_data[section][key] = cfg.get_value(section, key, _data[section][key])
	_loaded = true

static func save_settings() -> void:
	var cfg := ConfigFile.new()
	for section in _data.keys():
		for key in (_data[section] as Dictionary).keys():
			cfg.set_value(section, key, _data[section][key])
	cfg.save(PATH)

static func get_value(section: String, key: String) -> Variant:
	if not _loaded:
		load_settings()
	return _data.get(section, {}).get(key, DEFAULTS.get(section, {}).get(key))

static func set_value(section: String, key: String, value: Variant, apply := true) -> void:
	if not _loaded:
		load_settings()
	_data[section][key] = value
	if apply:
		match section:
			"video": apply_video()
			"audio": apply_audio()

static func reset_to_defaults() -> void:
	_data = DEFAULTS.duplicate(true)
	apply_all()

# ---------------------------------------------------------------- áp dụng
static func apply_all() -> void:
	apply_video()
	apply_audio()

static func apply_video() -> void:
	if Engine.is_editor_hint():
		return
	var mode := int(get_value("video", "window_mode"))
	match mode:
		1: DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN)
		2: DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
		_:
			if DisplayServer.window_get_mode() != DisplayServer.WINDOW_MODE_WINDOWED:
				DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
			var res: Vector2i = RESOLUTIONS[clampi(int(get_value("video", "resolution")), 0, RESOLUTIONS.size() - 1)]
			var screen := DisplayServer.window_get_current_screen()
			var usable := DisplayServer.screen_get_usable_rect(screen)
			res = Vector2i(mini(res.x, usable.size.x), mini(res.y, usable.size.y))
			if DisplayServer.window_get_size() != res:
				DisplayServer.window_set_size(res)
				DisplayServer.window_set_position(usable.position + (usable.size - res) / 2)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if bool(get_value("video", "vsync")) else DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = FPS_LIMITS[clampi(int(get_value("video", "fps_limit")), 0, FPS_LIMITS.size() - 1)]
	_apply_brightness_all()

static func apply_audio() -> void:
	for key in AUDIO_BUSES.keys():
		var idx := _ensure_bus(AUDIO_BUSES[key])
		var v := clampf(float(get_value("audio", key)), 0.0, 1.0)
		AudioServer.set_bus_volume_db(idx, linear_to_db(maxf(v, 0.0001)))
		AudioServer.set_bus_mute(idx, v <= 0.001)

static func _ensure_bus(bus_name: String) -> int:
	var idx := AudioServer.get_bus_index(bus_name)
	if idx >= 0:
		return idx
	AudioServer.add_bus()
	idx = AudioServer.bus_count - 1
	AudioServer.set_bus_name(idx, bus_name)
	AudioServer.set_bus_send(idx, "Master")
	return idx

# ---------------------------------------------------------------- độ sáng + tắt tiếng khi mất focus
static func _hook_tree() -> void:
	if _hooked or _tree == null:
		return
	_hooked = true
	_tree.node_added.connect(_on_node_added)
	var win := _tree.root
	win.focus_exited.connect(func():
		if bool(get_value("audio", "mute_unfocused")):
			AudioServer.set_bus_mute(0, true))
	win.focus_entered.connect(func():
		AudioServer.set_bus_mute(0, float(get_value("audio", "master")) <= 0.001))

static func _on_node_added(n: Node) -> void:
	if n is WorldEnvironment:
		_apply_brightness(n as WorldEnvironment)

static func _apply_brightness_all() -> void:
	if _tree == null or _tree.root == null:
		return
	for n in _tree.root.find_children("*", "WorldEnvironment", true, false):
		_apply_brightness(n as WorldEnvironment)

static func _apply_brightness(we: WorldEnvironment) -> void:
	if we.environment == null:
		return
	we.environment.adjustment_enabled = true
	we.environment.adjustment_brightness = clampf(float(get_value("video", "brightness")), 0.5, 1.5)
