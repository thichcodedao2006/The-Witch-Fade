## Menu Cài đặt trong game (Esc): tab Âm thanh + Điều khiển, nút về Main Menu.
## Esc chỉ bật menu khi không có UI / hội thoại / cutscene nào khác đang mở (xem _can_open).
## UI nào mở lên mà KHÔNG đổi GameState (shop, câu cá, hướng dẫn) thì add_to_group(BLOCKER_GROUP).
## Chơi bằng cảm ứng thì trang Điều khiển là hướng dẫn các nút trên màn hình (TWFTouchGuide).
## Mọi thay đổi có hiệu lực ngay, lưu vào user://settings.cfg khi đóng menu.
class_name TWFGameSettings
extends Control

const TAB_AUDIO := "Âm thanh"
const TAB_CTRL := "Điều khiển"
const BLOCKER_GROUP := &"esc_menu_blocker"
const PREVIEW_SECONDS := 3.0
const TRAIL_POINTS := 60
const PAD_SIZE := Vector2(500, 230)
const CONFLICT_TINT := Color(1.0, 0.55, 0.5)
const HINT := "Bấm vào ô phím rồi nhấn phím mới. Esc để huỷ, Backspace để xoá."
## Nhóm hiển thị trên trang Phím tắt: [tiêu đề, [[action, nhãn], ...]]. Action không có trong InputMap bị bỏ qua.
const BIND_GROUPS := [
	["Di chuyển", [[&"up", "Đi lên"], [&"down", "Đi xuống"], [&"left", "Sang trái"], [&"right", "Sang phải"],
		[&"sprint", "Chạy nhanh"], [&"dash", "Lướt"]]],
	["Chiến đấu", [[&"attack", "Tấn công"], [&"throw", "Ném"], [&"skill_1", "Kỹ năng 1"], [&"skill_2", "Kỹ năng 2"],
		[&"skill_3", "Kỹ năng 3"], [&"skill_4", "Kỹ năng 4"], [&"skill_cancel", "Huỷ kỹ năng"],
		[&"item_1", "Ô dùng nhanh 1"], [&"item_2", "Ô dùng nhanh 2"]]],
	["Tương tác", [[&"interact", "Tương tác"]]],
	["Mở sổ & bản đồ", [[&"open_book", "Sổ phù thủy"], [&"open_map", "Bản đồ"]]],
	["Giao diện", [[&"toggle_hud", "Ẩn / hiện HUD"]]],
]

## Phần của trang Điều khiển chỉ có nghĩa khi chơi bằng phím chuột.
const KEYBOARD_ONLY: Array[NodePath] = [^"Controls/DropCap", ^"Controls/TitleRest", ^"Controls/Rule",
	^"Controls/Binds", ^"Controls/Message", ^"Controls/Buttons/Defaults"]

@export var music_sample: AudioStream
## Mục "Chuột" (độ nhạy, đảo trục Y, ô thử) ở trang Điều khiển. Tạm ẩn: game ngắm theo vị trí con trỏ
## nên hai tuỳ chọn này chưa có tác dụng. Bật lại khi có camera xoay / kéo bằng chuột.
@export var show_mouse_options := false
@export var sfx_sample: AudioStream

@onready var book: TWFBookFrame = $Book
@onready var page_audio: Control = $Audio
@onready var page_ctrl: Control = $Controls
@onready var vol_sliders := {
	"master": $Audio/Rows/Master/Slider as HSlider,
	"music": $Audio/Rows/Music/Slider as HSlider,
	"sfx": $Audio/Rows/Sfx/Slider as HSlider,
}
@onready var eff_music: Label = $Audio/Preview/EffMusic/Value
@onready var eff_sfx: Label = $Audio/Preview/EffSfx/Value
@onready var btn_play_music: Button = $Audio/Preview/PlayMusic
@onready var btn_play_sfx: Button = $Audio/Preview/PlaySfx
@onready var preview: AudioStreamPlayer = $PreviewPlayer
@onready var bind_list: VBoxContainer = $Controls/Binds/List/VBox
@onready var bind_msg: Label = $Controls/Message
@onready var sld_sens: HSlider = $Controls/Rows/Sens/Slider
@onready var lbl_sens: Label = $Controls/Rows/Sens/Value
@onready var chk_invert: CheckBox = $Controls/Rows/Invert/Check
@onready var pad: Panel = $Controls/Rows/Pad
@onready var trail: Line2D = $Controls/Rows/Pad/Trail
@onready var cross: TextureRect = $Controls/Rows/Pad/Cross
@onready var pad_hint: Label = $Controls/Rows/Pad/Hint
@onready var modal: Control = $Modal
@onready var toast: Label = $Toast

var _touch_guide: TWFTouchGuide
var _syncing := false
var _tween: Tween
var _toast_tween: Tween
var _preview_timer: SceneTreeTimer
var _slots := {}            # action -> [Button, Button]
var _labels := {}           # action -> nhãn tiếng Việt
var _wait: Array = []       # [action, slot] đang chờ phím mới
var _hover: Array = []      # [action, slot] ô phím đang rê chuột (hiện mô tả ở dòng Message)
var _pad_pos := PAD_SIZE * 0.5
var _trail_fade := 0.0

func _ready() -> void:
	TWFUI.fit_control_centered(self, TWFUI.screen_size(self))
	if Engine.is_editor_hint():
		return
	get_viewport().size_changed.connect(func(): TWFUI.fit_control_centered(self, TWFUI.screen_size(self)))
	TWFSettings.ensure_loaded(get_tree())
	visible = false
	modal.visible = false
	book.tab_pressed.connect(_show_tab)
	# Âm thanh
	for key in vol_sliders.keys():
		(vol_sliders[key] as HSlider).value_changed.connect(func(v: float):
			if not _syncing:
				TWFSettings.set_value("audio", key, v / 100.0)
			_refresh_audio_labels())
	btn_play_music.pressed.connect(_play_preview.bind(btn_play_music, music_sample, "Music"))
	btn_play_sfx.pressed.connect(_play_preview.bind(btn_play_sfx, sfx_sample, "SFX"))
	btn_play_music.disabled = music_sample == null
	btn_play_sfx.disabled = sfx_sample == null
	# Điều khiển
	_build_binds()
	sld_sens.value_changed.connect(func(v: float):
		if not _syncing:
			TWFSettings.set_value("controls", "mouse_sensitivity", v)
		lbl_sens.text = "%.2f" % v)
	chk_invert.toggled.connect(func(on: bool):
		if not _syncing:
			TWFSettings.set_value("controls", "invert_y", on))
	pad.gui_input.connect(_on_pad_input)
	for path in ["Controls/DropCap2", "Controls/TitleRest2", "Controls/Rule2", "Controls/Rows"]:
		var n := get_node_or_null(path) as CanvasItem
		if n:
			n.visible = show_mouse_options
	pad.mouse_entered.connect(func(): pad_hint.visible = false; Input.mouse_mode = Input.MOUSE_MODE_HIDDEN)
	pad.mouse_exited.connect(_leave_pad)
	# Nút chung
	for path in ["Audio/Home", "Controls/Home"]:
		(get_node(path) as Button).pressed.connect(_open_modal)
	for path in ["Audio/Buttons/Done", "Controls/Buttons/Done"]:
		(get_node(path) as Button).pressed.connect(close)
	($Audio/Buttons/Defaults as Button).pressed.connect(func():
		TWFSettings.reset_section("audio")
		_sync()
		_show_toast("Đã trả về mặc định."))
	($Controls/Buttons/Defaults as Button).pressed.connect(func():
		TWFSettings.reset_section("controls")
		TWFSettings.reset_keybinds()
		_wait.clear()
		_sync()
		_show_toast("Đã trả về mặc định."))
	($Modal/Box/VBox/Buttons/Stay as Button).pressed.connect(_close_modal)
	($Modal/Box/VBox/Buttons/Go as Button).pressed.connect(_go_main_menu)
	TWFTouch.add_listener(_refresh_touch_guide)
	_refresh_touch_guide()

func _exit_tree() -> void:
	TWFTouch.remove_listener(_refresh_touch_guide)

func _refresh_touch_guide() -> void:
	var touch := TWFTouch.is_active()
	for path in KEYBOARD_ONLY:
		(get_node(path) as CanvasItem).visible = not touch
	if _touch_guide:
		_touch_guide.visible = touch

# ---------------------------------------------------------------- mở / đóng
## Không có bảng, hội thoại hay cutscene nào khác đang chiếm màn hình.
func can_open() -> bool:
	return _can_open()

## Nút ba gạch của bản cảm ứng: mở nếu được, giống bấm Esc.
func request_open() -> void:
	if not visible and _can_open():
		open()

func _can_open() -> bool:
	if GameManager.state != Constants.GameState.PLAYING or GameManager.is_changing_area():
		return false
	if CutsceneDirector.is_playing() or DialogManager.is_running():
		return false
	for n in get_tree().get_nodes_in_group(BLOCKER_GROUP):
		if n is CanvasItem:
			if (n as CanvasItem).is_visible_in_tree():
				return false
		elif n is CanvasLayer:
			if (n as CanvasLayer).visible:
				return false
		elif n.is_processing_unhandled_input():
			return false
	return true

func open() -> void:
	GameManager.set_state(Constants.GameState.PAUSED)
	_sync()
	_show_tab(TAB_AUDIO)
	visible = true
	modulate.a = 0.0
	if _tween: _tween.kill()
	_tween = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_tween.tween_property(self, "modulate:a", 1.0, 0.22)

func close() -> void:
	if not visible:
		return
	_finish_closing()
	if _tween: _tween.kill()
	_tween = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	_tween.tween_property(self, "modulate:a", 0.0, 0.16)
	_tween.tween_callback(func(): visible = false)
	if GameManager.state == Constants.GameState.PAUSED:
		GameManager.set_state(Constants.GameState.PLAYING)

## Việc chung khi rời menu (đóng hoặc về Main Menu): lưu, huỷ chờ phím, trả chuột.
func _finish_closing() -> void:
	TWFSettings.save_settings()
	_wait.clear()
	_hover.clear()
	_refresh_binds()
	modal.visible = false
	preview.stop()
	_leave_pad()

func _show_tab(tab: String) -> void:
	book.active_tab = tab
	page_audio.visible = tab == TAB_AUDIO
	page_ctrl.visible = tab == TAB_CTRL
	if tab == TAB_CTRL and TWFTouch.is_active() and _touch_guide == null:
		_touch_guide = TWFTouchGuide.new()          # chỉ dựng khi cần: hầu hết lượt chơi không mở trang này
		_touch_guide.name = "TouchGuide"
		page_ctrl.add_child(_touch_guide)
		page_ctrl.move_child(_touch_guide, 0)
	if tab != TAB_CTRL:
		_wait.clear()
		_refresh_binds()

# ---------------------------------------------------------------- nhập liệu
func _input(e: InputEvent) -> void:
	if not visible:
		if e.is_action_pressed(&"ui_cancel") and not e.is_echo() and _can_open():
			get_viewport().set_input_as_handled()
			open()
		return
	if not _wait.is_empty():
		_capture(e)
		return
	if e.is_action_pressed(&"ui_cancel") and not e.is_echo():
		get_viewport().set_input_as_handled()
		if modal.visible:
			_close_modal()
		else:
			close()
		return
	var k := e as InputEventKey
	if k and k.pressed and not k.echo and k.keycode == KEY_TAB and not modal.visible:
		get_viewport().set_input_as_handled()
		_show_tab(TAB_CTRL if page_audio.visible else TAB_AUDIO)

## Đang mở menu: không cho phím lọt xuống Sổ / Bản đồ / game (chúng vẫn chạy khi pause).
func _unhandled_input(_e: InputEvent) -> void:
	if visible:
		get_viewport().set_input_as_handled()

func _process(dt: float) -> void:
	if not visible or trail.get_point_count() == 0:
		return
	_trail_fade += dt
	while _trail_fade > 0.06 and trail.get_point_count() > 0:
		_trail_fade -= 0.06
		trail.remove_point(0)

# ---------------------------------------------------------------- âm thanh
func _refresh_audio_labels() -> void:
	for key in vol_sliders.keys():
		var s := vol_sliders[key] as HSlider
		(s.get_parent().get_node("Value") as Label).text = str(roundi(s.value))
	var master := (vol_sliders["master"] as HSlider).value / 100.0
	eff_music.text = "%d%%" % roundi(master * (vol_sliders["music"] as HSlider).value)
	eff_sfx.text = "%d%%" % roundi(master * (vol_sliders["sfx"] as HSlider).value)

func _play_preview(btn: Button, stream: AudioStream, bus: String) -> void:
	preview.stop()
	preview.stream = stream
	preview.bus = bus
	preview.play()
	for b in [btn_play_music, btn_play_sfx]:
		(b as Button).remove_theme_color_override("font_color")
	btn.add_theme_color_override("font_color", Color(0.557, 0.122, 0.133))
	var t := get_tree().create_timer(PREVIEW_SECONDS, true)
	_preview_timer = t
	t.timeout.connect(func():
		if _preview_timer != t:
			return                                   # đã bấm nghe thử khác
		preview.stop()
		btn.remove_theme_color_override("font_color"))

# ---------------------------------------------------------------- phím tắt
## Danh sách hành động lấy từ dữ liệu (BIND_GROUPS × InputMap) nên dựng lúc chạy; kiểu dáng ở theme "BindTheme" trong scene.
func _build_binds() -> void:
	var known := TWFSettings.rebindable_actions()
	for group in BIND_GROUPS:
		var acts: Array = (group[1] as Array).filter(func(a): return a[0] in known)
		if acts.is_empty():
			continue
		var head := Label.new()
		head.theme_type_variation = &"InkHeadingS"
		head.text = group[0]
		head.custom_minimum_size.y = 52
		head.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
		bind_list.add_child(head)
		for a in acts:
			var action: StringName = a[0]
			_labels[action] = a[1]
			var row := HBoxContainer.new()
			row.custom_minimum_size.y = 48
			row.add_theme_constant_override("separation", 10)
			var lbl := Label.new()
			lbl.theme_type_variation = &"InkLabel"
			lbl.text = a[1]
			lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			row.add_child(lbl)
			var btns: Array[Button] = []
			for i in TWFSettings.SLOTS:
				var b := Button.new()
				b.custom_minimum_size = Vector2(96, 44)
				b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
				b.clip_text = true
				# Không dùng tooltip mặc định của Godot (khung TooltipPanel của theme dành cho
				# bảng thông tin lớn, co nhỏ bị vỡ): mô tả hiện ở dòng Message dưới danh sách.
				b.mouse_entered.connect(_on_bind_hover.bind(action, i, true))
				b.mouse_exited.connect(_on_bind_hover.bind(action, i, false))
				b.pressed.connect(_start_wait.bind(action, i))
				row.add_child(b)
				btns.append(b)
			_slots[action] = btns
			bind_list.add_child(row)

func _start_wait(action: StringName, slot: int) -> void:
	if not _wait.is_empty():
		return
	_wait = [action, slot]
	_refresh_binds()

func _capture(e: InputEvent) -> void:
	if e is InputEventMouseMotion:
		return
	get_viewport().set_input_as_handled()
	if not TWFSettings.is_bindable(e):
		return
	var k := e as InputEventKey
	if k and k.physical_keycode == KEY_ESCAPE:
		_wait.clear()
	elif k and k.physical_keycode in [KEY_BACKSPACE, KEY_DELETE]:
		_assign(null)
	else:
		_assign(e)
	_refresh_binds()

func _assign(e: InputEvent) -> void:
	TWFSettings.set_slot(_wait[0], _wait[1], e)
	_wait.clear()

func _refresh_binds() -> void:
	var clashes := TWFSettings.conflicts()
	for action in _slots.keys():
		for i in TWFSettings.SLOTS:
			var b: Button = _slots[action][i]
			var ev := TWFSettings.get_slot(action, i)
			var txt := TWFSettings.event_text(ev)
			var waiting: bool = _wait.size() == 2 and _wait[0] == action and _wait[1] == i
			b.text = "…" if waiting else (txt if ev else "—")
			b.modulate = Color(1, 1, 1, 0.45) if ev == null and not waiting \
				else (CONFLICT_TINT if clashes.has(txt) else Color.WHITE)
	_refresh_message(clashes)

func _on_bind_hover(action: StringName, slot: int, on: bool) -> void:
	if on:
		_hover = [action, slot]
	elif _hover.size() == 2 and _hover[0] == action and _hover[1] == slot:
		_hover = []
	_refresh_message(TWFSettings.conflicts())

## Dòng hướng dẫn dưới danh sách phím. Ưu tiên: đang chờ phím > đang rê ô phím > phím trùng > gợi ý chung.
func _refresh_message(clashes: Dictionary) -> void:
	bind_msg.remove_theme_color_override("font_color")
	if not _wait.is_empty():
		bind_msg.text = "Nhấn phím mới cho “%s”… (Esc huỷ, Backspace xoá)" % _labels.get(_wait[0], _wait[0])
	elif _hover.size() == 2:
		var ev := TWFSettings.get_slot(_hover[0], _hover[1])
		bind_msg.text = "%s · %s: %s — bấm để đổi." % [_labels.get(_hover[0], String(_hover[0])),
			"Phím chính" if _hover[1] == 0 else "Phím phụ",
			TWFSettings.event_text(ev) if ev else "(trống)"]
	elif not clashes.is_empty():
		var key: String = clashes.keys()[0]
		var names: Array = (clashes[key] as Array).map(func(a): return _labels.get(a, String(a)))
		bind_msg.text = "Phím %s đang trùng: %s." % [key, " và ".join(names)]
		bind_msg.add_theme_color_override("font_color", Color(0.557, 0.122, 0.133))
	else:
		bind_msg.text = HINT

# ---------------------------------------------------------------- chuột
func _on_pad_input(e: InputEvent) -> void:
	var mm := e as InputEventMouseMotion
	if mm == null:
		return
	var d := mm.relative * TWFSettings.mouse_sensitivity()
	if TWFSettings.invert_y():
		d.y = -d.y
	_pad_pos = (_pad_pos + d).clamp(Vector2.ZERO, PAD_SIZE)
	trail.add_point(_pad_pos)
	if trail.get_point_count() > TRAIL_POINTS:
		trail.remove_point(0)
	_trail_fade = 0.0
	cross.position = _pad_pos - cross.size * 0.5

func _leave_pad() -> void:
	pad_hint.visible = true
	if Input.mouse_mode == Input.MOUSE_MODE_HIDDEN:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

# ---------------------------------------------------------------- về Main Menu
func _open_modal() -> void:
	modal.visible = true
	($Modal/Box/VBox/Buttons/Stay as Button).grab_focus()

func _close_modal() -> void:
	modal.visible = false

func _go_main_menu() -> void:
	_finish_closing()
	visible = false
	GameManager.return_to_main_menu()

# ---------------------------------------------------------------- đồng bộ UI
func _sync() -> void:
	_syncing = true
	for key in vol_sliders.keys():
		(vol_sliders[key] as HSlider).value = roundf(float(TWFSettings.get_value("audio", key)) * 100.0)
	sld_sens.value = TWFSettings.mouse_sensitivity()
	chk_invert.button_pressed = TWFSettings.invert_y()
	_syncing = false
	_refresh_audio_labels()
	lbl_sens.text = "%.2f" % sld_sens.value
	_refresh_binds()

func _show_toast(text: String) -> void:
	toast.text = text
	if _toast_tween: _toast_tween.kill()
	toast.modulate.a = 1.0
	_toast_tween = create_tween()
	_toast_tween.tween_interval(1.6)
	_toast_tween.tween_property(toast, "modulate:a", 0.0, 0.3)
