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
		"screen_flash": true,
		"particles": 1.0,          # 0–1, nhân vào amount_ratio của mọi GPUParticles
	},
	"audio": {
		"master": 0.8,
		"music": 0.7,
		"sfx": 0.8,
		"voice": 0.9,
		"mute_unfocused": true,
	},
	"controls": {
		"mouse_sensitivity": 1.0,  # 0.1–3.0
		"invert_y": false,
	},
}

## Phím đã đổi: action -> Array[InputEvent]. Action không có ở đây = dùng mặc định của Project Settings.
static var _binds: Dictionary = {}
static var _keybind_listeners: Array[Callable] = []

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
	_binds.clear()
	if cfg.has_section("keybinds"):
		for action in cfg.get_section_keys("keybinds"):
			if InputMap.has_action(action) or EXTRA_ACTIONS.has(StringName(action)):
				_binds[StringName(action)] = cfg.get_value("keybinds", action)
	_loaded = true

static func save_settings() -> void:
	var cfg := ConfigFile.new()
	for section in _data.keys():
		for key in (_data[section] as Dictionary).keys():
			cfg.set_value(section, key, _data[section][key])
	for action in _binds.keys():
		cfg.set_value("keybinds", action, _binds[action])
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

## Trả một mục ("video" / "audio" / "controls") về mặc định. Phím: reset_keybinds().
static func reset_section(section: String) -> void:
	_data[section] = (DEFAULTS[section] as Dictionary).duplicate(true)
	apply_all()

## Chỉ reset hình ảnh / âm thanh / chuột. Phím: reset_keybinds().
static func reset_to_defaults() -> void:
	var binds := _binds
	_data = DEFAULTS.duplicate(true)
	_binds = binds
	apply_all()

# ---------------------------------------------------------------- áp dụng
static func apply_all() -> void:
	apply_video()
	apply_audio()
	apply_keybinds()

## Trên điện thoại, trang web tự lên toàn màn hình khi chạm (tools/web_export/pick_build.js). Game mà đặt lại
## chế độ "Cửa sổ" thì mỗi lần chỉnh Cài đặt lại bị đẩy ra khỏi toàn màn hình.
static func controls_window() -> bool:
	return not MobileWeb.active()

static func apply_video() -> void:
	if Engine.is_editor_hint():
		return
	if controls_window():
		_apply_window()
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if bool(get_value("video", "vsync")) else DisplayServer.VSYNC_DISABLED)
	MobileWeb.limit_fps(FPS_LIMITS[clampi(int(get_value("video", "fps_limit")), 0, FPS_LIMITS.size() - 1)])
	_apply_brightness_all()
	_apply_particles_all()

static func _apply_window() -> void:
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
	AudioServer.bus_count += 1      # đừng dùng add_bus(): trên web nó làm mọi tiếng giao cho trình duyệt bị câm (mobile_audio_check)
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
	elif n is GPUParticles3D or n is GPUParticles2D:
		_apply_particles(n)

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

# ---------------------------------------------------------------- VFX
static func shake_enabled() -> bool:
	return bool(get_value("video", "screen_shake"))

static func flash_enabled() -> bool:
	return bool(get_value("video", "screen_flash"))

static func _apply_particles_all() -> void:
	if _tree == null or _tree.root == null:
		return
	for n in _tree.root.find_children("*", "GPUParticles3D", true, false):
		_apply_particles(n)
	for n in _tree.root.find_children("*", "GPUParticles2D", true, false):
		_apply_particles(n)

## Giữ amount_ratio gốc trong meta: node trong pool được add lại nhiều lần không bị nhân dồn.
static func _apply_particles(p: Node) -> void:
	if not p.has_meta(&"twf_base_ratio"):
		p.set_meta(&"twf_base_ratio", p.get("amount_ratio"))
	p.set("amount_ratio", float(p.get_meta(&"twf_base_ratio")) * clampf(float(get_value("video", "particles")), 0.0, 1.0))

# ---------------------------------------------------------------- Điều khiển
## Action mở Sổ / Bản đồ / ẩn HUD: thêm lúc chạy (không sửa project.godot) để đổi phím được.
const EXTRA_ACTIONS := {
	&"open_book": KEY_TAB,
	&"open_map": KEY_M,
	&"toggle_hud": KEY_H,
}

static func add_keybind_listener(cb: Callable) -> void:
	if not _keybind_listeners.has(cb):
		_keybind_listeners.append(cb)

## Vẽ lại mọi nhãn phím trên UI (dùng khi đổi giữa phím chuột và cảm ứng).
static func refresh_key_labels() -> void:
	_notify_keybinds_changed()

static func _notify_keybinds_changed() -> void:
	var alive: Array[Callable] = []
	for cb in _keybind_listeners:
		if cb.is_valid():
			alive.append(cb)
			cb.call()
	_keybind_listeners = alive
## Số ô phím mỗi action hiện trên UI (chính + phụ).
const SLOTS := 2
const MOUSE_NAMES := {
	MOUSE_BUTTON_LEFT: "Chuột trái", MOUSE_BUTTON_RIGHT: "Chuột phải", MOUSE_BUTTON_MIDDLE: "Chuột giữa",
	MOUSE_BUTTON_XBUTTON1: "Chuột 4", MOUSE_BUTTON_XBUTTON2: "Chuột 5",
}

## shortcut: chưa có chỗ nào dùng — game ngắm theo vị trí chuột tuyệt đối. Nhân vào InputEventMouseMotion.relative khi có camera xoay / kéo bằng chuột.
static func mouse_sensitivity() -> float:
	return clampf(float(get_value("controls", "mouse_sensitivity")), 0.1, 3.0)

static func invert_y() -> bool:
	return bool(get_value("controls", "invert_y"))

## Các action người chơi được đổi phím: khai báo trong Project Settings (trừ ui_* và dialogic_*) + EXTRA_ACTIONS.
static func rebindable_actions() -> Array[StringName]:
	var out: Array[StringName] = []
	for prop in ProjectSettings.get_property_list():
		var n: String = prop.name
		if not n.begins_with("input/"):
			continue
		var action := n.trim_prefix("input/")
		if action.begins_with("ui_") or action.begins_with("dialogic_"):
			continue
		out.append(StringName(action))
	for a in EXTRA_ACTIONS.keys():
		out.append(a)
	return out

static func default_events(action: StringName) -> Array:
	if EXTRA_ACTIONS.has(action):
		var k := InputEventKey.new()
		k.physical_keycode = EXTRA_ACTIONS[action]
		return [k]
	var d: Variant = ProjectSettings.get_setting("input/" + action)
	return (d as Dictionary).get("events", []) if d is Dictionary else []

## Phím ở ô `slot` (0 = chính, 1 = phụ) của action, null = trống.
static func get_slot(action: StringName, slot: int) -> InputEvent:
	var evs := InputMap.action_get_events(action) if InputMap.has_action(action) else []
	return evs[slot] if slot < evs.size() else null

## Gán phím cho ô `slot`; event = null để xoá ô. Không tự gỡ phím trùng ở action khác: UI báo bằng conflicts().
## Gọi save_settings() khi đóng menu để lưu.
static func set_slot(action: StringName, slot: int, event: InputEvent) -> void:
	if not InputMap.has_action(action):
		return
	var evs: Array = InputMap.action_get_events(action)
	if event != null:
		event = clean_event(event)
		evs = evs.filter(func(e): return not e.is_match(event, true))   # cùng action có sẵn phím này: dời sang ô mới
	if slot < evs.size():
		if event == null:
			evs.remove_at(slot)
		else:
			evs[slot] = event
	elif event != null:
		evs.append(event)
	_set_events(action, evs)

## Phím bị nhiều action dùng chung: event_text -> [action...]. Chỉ xét SLOTS ô đầu mỗi action.
static func conflicts() -> Dictionary:
	var by_key := {}
	for action in rebindable_actions():
		for i in SLOTS:
			var e := get_slot(action, i)
			if e == null:
				continue
			var key := event_text(e)
			if not by_key.has(key):
				by_key[key] = []
			if not action in by_key[key]:
				by_key[key].append(action)
	var out := {}
	for key in by_key.keys():
		if (by_key[key] as Array).size() > 1:
			out[key] = by_key[key]
	return out

static func event_text(e: InputEvent) -> String:
	if e == null:
		return ""
	if e is InputEventKey:
		var k := e as InputEventKey
		var code := k.keycode
		if k.physical_keycode != KEY_NONE:
			code = k.physical_keycode
			if DisplayServer.get_name() != "headless":   # headless không có bàn phím thật
				code = DisplayServer.keyboard_get_keycode_from_physical(k.physical_keycode)
		return OS.get_keycode_string(code)
	if e is InputEventMouseButton:
		var b := (e as InputEventMouseButton).button_index
		return MOUSE_NAMES.get(b, "Chuột %d" % b)
	if e is InputEventJoypadButton:
		return "Tay cầm %d" % (e as InputEventJoypadButton).button_index
	return e.as_text()

static func reset_keybinds() -> void:
	_binds.clear()
	apply_keybinds()

static func apply_keybinds() -> void:
	for action in EXTRA_ACTIONS.keys():
		if not InputMap.has_action(action):
			InputMap.add_action(action)
	for action in rebindable_actions():
		if not InputMap.has_action(action):
			continue
		InputMap.action_erase_events(action)
		for e in _binds.get(action, default_events(action)):
			InputMap.action_add_event(action, e)
	_notify_keybinds_changed()

static func _set_events(action: StringName, events: Array) -> void:
	_binds[action] = events
	InputMap.action_erase_events(action)
	for e in events:
		InputMap.action_add_event(action, e)
	_notify_keybinds_changed()

## Event gán được làm phím: bàn phím / nút chuột (trừ cuộn) / nút tay cầm, đang nhấn.
static func is_bindable(e: InputEvent) -> bool:
	if e is InputEventKey:
		return e.pressed and not e.echo
	if e is InputEventMouseButton:
		var b := (e as InputEventMouseButton).button_index
		return e.pressed and not b in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN, MOUSE_BUTTON_WHEEL_LEFT, MOUSE_BUTTON_WHEEL_RIGHT]
	return e is InputEventJoypadButton and e.pressed

## Bản sạch của event: bỏ trạng thái nhấn / vị trí chuột; phím lưu theo physical_keycode như Project Settings.
static func clean_event(e: InputEvent) -> InputEvent:
	if e is InputEventKey:
		var k := InputEventKey.new()
		k.physical_keycode = (e as InputEventKey).physical_keycode
		return k
	if e is InputEventMouseButton:
		var m := InputEventMouseButton.new()
		m.button_index = (e as InputEventMouseButton).button_index
		return m
	var j := InputEventJoypadButton.new()
	j.button_index = (e as InputEventJoypadButton).button_index
	return j
