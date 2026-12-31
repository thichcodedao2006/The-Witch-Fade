## Sổ phù thủy – trang Cài đặt (dùng khung BookFrame chung).
## Trang trái: Hình ảnh · Trang phải: Âm thanh. Thay đổi có hiệu lực ngay, lưu khi đóng sổ.
## Dùng được ở Main Menu (open()/close()) và có thể gắn vào WitchBook sau này.
extends Control
class_name TWFSettingsPage

signal closed

@onready var book: TWFBookFrame = $Book
# Hình ảnh
@onready var opt_window: OptionButton = $Left/Rows/WindowMode/Control
@onready var opt_res: OptionButton = $Left/Rows/Resolution/Control
@onready var chk_vsync: CheckBox = $Left/Rows/VSync/Control
@onready var opt_fps: OptionButton = $Left/Rows/FpsLimit/Control
@onready var sld_bright: HSlider = $Left/Rows/Brightness/Control/Slider
@onready var lbl_bright: Label = $Left/Rows/Brightness/Control/Value
@onready var chk_shake: CheckBox = $Left/Rows/ScreenShake/Control
# Âm thanh
@onready var sliders := {
	"master": $Right/Rows/Master/Control/Slider as HSlider,
	"music": $Right/Rows/Music/Control/Slider as HSlider,
	"sfx": $Right/Rows/Sfx/Control/Slider as HSlider,
	"voice": $Right/Rows/Voice/Control/Slider as HSlider,
}
@onready var chk_mute: CheckBox = $Right/Rows/MuteUnfocused/Control
@onready var btn_defaults: Button = $Right/Buttons/Defaults
@onready var btn_done: Button = $Right/Buttons/Done

var _syncing := false
var _tween: Tween

func _ready() -> void:
	TWFUI.fit_control_centered(self, TWFUI.screen_size(self))
	if Engine.is_editor_hint():
		return
	get_viewport().size_changed.connect(func(): TWFUI.fit_control_centered(self, TWFUI.screen_size(self)))
	($Book/Tabs as Control).visible = false
	($Book/TitlePanel/Title as Label).text = "Cài đặt"
	TWFSettings.ensure_loaded(get_tree())
	_fill_options()
	for path in ["Left/Rows/WindowMode", "Left/Rows/Resolution"]:
		(get_node(path) as CanvasItem).visible = TWFSettings.controls_window()
	_sync_from_settings()
	opt_window.item_selected.connect(func(i): _apply_setting("video", "window_mode", i); opt_res.disabled = i != 0)
	opt_res.item_selected.connect(func(i): _apply_setting("video", "resolution", i))
	chk_vsync.toggled.connect(func(on): _apply_setting("video", "vsync", on))
	opt_fps.item_selected.connect(func(i): _apply_setting("video", "fps_limit", i))
	sld_bright.value_changed.connect(func(v): _apply_setting("video", "brightness", v); _update_labels())
	chk_shake.toggled.connect(func(on): _apply_setting("video", "screen_shake", on))
	for key in sliders.keys():
		(sliders[key] as HSlider).value_changed.connect(func(v): _apply_setting("audio", key, v / 100.0); _update_labels())
	chk_mute.toggled.connect(func(on): _apply_setting("audio", "mute_unfocused", on))
	btn_defaults.pressed.connect(func(): TWFSettings.reset_to_defaults(); _sync_from_settings())
	btn_done.pressed.connect(close)

func _fill_options() -> void:
	opt_window.clear()
	for t in TWFSettings.WINDOW_MODES:
		opt_window.add_item(t)
	opt_res.clear()
	for r in TWFSettings.RESOLUTIONS:
		opt_res.add_item("%d × %d" % [r.x, r.y])
	opt_fps.clear()
	for f in TWFSettings.FPS_LIMITS:
		opt_fps.add_item("Không giới hạn" if f == 0 else "%d FPS" % f)

func _sync_from_settings() -> void:
	_syncing = true
	opt_window.select(int(TWFSettings.get_value("video", "window_mode")))
	opt_res.select(int(TWFSettings.get_value("video", "resolution")))
	opt_res.disabled = opt_window.selected != 0
	chk_vsync.set_pressed_no_signal(bool(TWFSettings.get_value("video", "vsync")))
	opt_fps.select(int(TWFSettings.get_value("video", "fps_limit")))
	sld_bright.set_value_no_signal(float(TWFSettings.get_value("video", "brightness")))
	chk_shake.set_pressed_no_signal(bool(TWFSettings.get_value("video", "screen_shake")))
	for key in sliders.keys():
		(sliders[key] as HSlider).set_value_no_signal(round(float(TWFSettings.get_value("audio", key)) * 100.0))
	chk_mute.set_pressed_no_signal(bool(TWFSettings.get_value("audio", "mute_unfocused")))
	_update_labels()
	_syncing = false

func _update_labels() -> void:
	lbl_bright.text = "%d%%" % roundi(sld_bright.value * 100.0)
	for key in sliders.keys():
		var s := sliders[key] as HSlider
		(s.get_parent().get_node("Value") as Label).text = str(roundi(s.value))

func _apply_setting(section: String, key: String, value: Variant) -> void:
	if _syncing:
		return
	TWFSettings.set_value(section, key, value)

# ---------------------------------------------------------------- mở / đóng
func open() -> void:
	_sync_from_settings()
	visible = true
	modulate.a = 0.0
	if _tween: _tween.kill()
	_tween = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_tween.tween_property(self, "modulate:a", 1.0, 0.22)
	(opt_window if opt_window.is_visible_in_tree() else btn_done).grab_focus.call_deferred()

func close() -> void:
	if not visible:
		return
	TWFSettings.save_settings()
	if _tween: _tween.kill()
	_tween = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	_tween.tween_property(self, "modulate:a", 0.0, 0.16)
	_tween.tween_callback(func(): visible = false; closed.emit())

func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		close()
