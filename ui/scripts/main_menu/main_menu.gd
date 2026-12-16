## Màn hình chính (Main Menu): nền khu rừng Mộc làm mờ lay theo gió, nhân vật chính giữ quả cầu lửa ở góc phải,
## tên game + các nút (Chơi tiếp – chỉ khi có file save / Bắt đầu chơi / Cài đặt / Thoát) ở bên trái. Cài đặt mở trang sách TWFSettingsPage.
##
## Cấu trúc: MainMenu (Control phủ cửa sổ, không scale)
##   ├─ Screen   (khung thiết kế 1920×1080, được TWFUI.fit_control thu về viewport 480×270 – đường viền xanh trong editor)
##   ├─ Settings (trang sách Cài đặt, tự fit_control_centered)
##   └─ Fade     (màn đen chuyển cảnh)
extends Control
class_name TWFMainMenu

## Scene bắt đầu khi bấm "Bắt đầu chơi".
@export_file("*.tscn") var start_scene := "res://levels/level1/wood.tscn"
## Nhạc nền menu (tuỳ chọn) – phát qua bus "Music".
@export var menu_music: AudioStream
## Âm thanh khi rê/bấm nút (tuỳ chọn) – phát qua bus "SFX".
@export var hover_sound: AudioStream
@export var click_sound: AudioStream
## Cutscene mở đầu (scene có node gốc là Cutscene, vd. Sổ chuyện), chiếu khi bấm "Bắt đầu chơi",
## xong mới nạp start_scene. Trống: vào thẳng game.
@export_file("*.tscn") var intro_cutscene := "res://scenes/cutscenes/storybook/storybook_full.tscn"

@onready var screen: Control = $Screen
@onready var buttons: VBoxContainer = $Screen/Menu/Buttons
@onready var btn_start: Button = $Screen/Menu/Buttons/Start
@onready var btn_settings: Button = $Screen/Menu/Buttons/Settings
@onready var btn_quit: Button = $Screen/Menu/Buttons/Quit
@onready var menu: Control = $Screen/Menu
@onready var confirm: Control = $Screen/QuitConfirm
@onready var settings: TWFSettingsPage = $Settings
@onready var fade: ColorRect = $Fade
@onready var bg_back: Control = $Screen/Background/Back
@onready var bg_front: Control = $Screen/Background/Front
@onready var rays: CanvasItem = $Screen/Background/LightRays
@onready var music: AudioStreamPlayer = $Music
@onready var sfx: AudioStreamPlayer = $Sfx

var _busy := false
## Nút "Chơi tiếp": tạo lúc chạy bằng cách nhân bản nút Start (không cần sửa main_menu.tscn).
var btn_continue: Button
var _btn_tweens: Dictionary = {}
var _t := 0.0
## true khi code tự chuyển focus (intro, đóng Cài đặt / hộp Thoát): không kêu tiếng hover.
var _quiet_focus := false

func _ready() -> void:
	TWFUI.fit_control(screen, TWFUI.screen_size(self))
	if Engine.is_editor_hint():
		return
	# KHÔNG preload wood ở đây: Compatibility vẫn đẩy texture / mesh lên GPU ở luồng chính → menu giật, đơ.
	# Map được nạp dưới màn đen sau khi bấm chơi (GameManager.start_game / SaveManager tự nạp).
	get_viewport().size_changed.connect(func(): TWFUI.fit_control(screen, TWFUI.screen_size(self)))
	TWFSettings.ensure_loaded(get_tree())
	get_tree().paused = false
	settings.visible = false
	confirm.visible = false
	settings.closed.connect(_on_settings_closed)
	_make_continue_button()
	for b in buttons.get_children():
		var btn := b as Button
		btn.mouse_entered.connect(func():
			if btn.focus_mode != Control.FOCUS_NONE:
				btn.grab_focus())
		btn.focus_entered.connect(_on_btn_focus.bind(btn, true))
		btn.focus_exited.connect(_on_btn_focus.bind(btn, false))
		_on_btn_focus(btn, false, true)
	btn_start.pressed.connect(_on_start)
	if btn_continue:
		btn_continue.pressed.connect(_on_continue)
	btn_settings.pressed.connect(_on_settings)
	btn_quit.pressed.connect(_on_quit)
	($Screen/QuitConfirm/Panel/Box/Buttons/Yes as Button).pressed.connect(func(): _click(); get_tree().quit())
	($Screen/QuitConfirm/Panel/Box/Buttons/No as Button).pressed.connect(_close_confirm)
	music.bus = "Music"
	sfx.bus = "SFX"
	AudioManager.stop_world_audio(0.3)             # còn sót âm môi trường / SFX của map (về từ game) thì tắt
	AudioManager.play_music(_looped(menu_music))   # vào game thì AreaAudio của map tự chuyển bài
	_intro()

func _process(dt: float) -> void:
	_t += dt
	# nền "thở" nhẹ + trôi chậm (parallax giữa 2 lớp)
	var s := 1.04 + 0.012 * sin(_t * 0.21)
	bg_back.pivot_offset = bg_back.size * 0.5
	bg_front.pivot_offset = bg_front.size * 0.5
	rays.modulate.a = 0.18 + 0.06 * sin(_t * 0.7) + 0.03 * sin(_t * 1.9)
	bg_back.scale = Vector2(s, s)
	bg_back.position = Vector2(sin(_t * 0.13) * 10.0, cos(_t * 0.11) * 5.0)
	bg_front.scale = Vector2(s + 0.02, s + 0.02)
	bg_front.position = Vector2(sin(_t * 0.13) * 22.0, cos(_t * 0.11) * 9.0)
	screen.modulate = Color.WHITE * clampf(float(TWFSettings.get_value("video", "brightness")), 0.5, 1.5)
	screen.modulate.a = 1.0

# ---------------------------------------------------------------- xuất hiện
func _intro() -> void:
	fade.visible = true
	fade.modulate.a = 1.0
	menu.modulate.a = 0.0
	menu.position.x -= 40.0
	var tw := create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(fade, "modulate:a", 0.0, 1.2)
	tw.parallel().tween_property(menu, "modulate:a", 1.0, 1.0).set_delay(0.5)
	tw.parallel().tween_property(menu, "position:x", menu.position.x + 40.0, 1.0).set_delay(0.5)
	tw.tween_callback(func(): fade.visible = false; _focus_quiet(btn_continue if btn_continue and not btn_continue.disabled else btn_start))

# ---------------------------------------------------------------- nút
func _on_btn_focus(btn: Button, on: bool, immediate := false) -> void:
	var glow := btn.get_node("Glow") as CanvasItem
	var marker := btn.get_node("Marker") as CanvasItem
	var label := btn.get_node("Label") as Control
	if _btn_tweens.has(btn) and is_instance_valid(_btn_tweens[btn]):
		(_btn_tweens[btn] as Tween).kill()
	var col := Color("#FFE7B0") if on else Color("#E4D6A9")
	if immediate:
		glow.modulate.a = 1.0 if on else 0.0
		marker.modulate.a = 1.0 if on else 0.0
		label.position.x = 72.0 if on else 56.0
		label.add_theme_color_override("font_color", col)
		return
	if on and not _busy and not _quiet_focus:
		_play(hover_sound)
	var tw := create_tween().set_parallel(true).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(glow, "modulate:a", 1.0 if on else 0.0, 0.18)
	tw.tween_property(marker, "modulate:a", 1.0 if on else 0.0, 0.18)
	tw.tween_property(label, "position:x", 72.0 if on else 56.0, 0.18)
	label.add_theme_color_override("font_color", col)
	_btn_tweens[btn] = tw

func _on_start() -> void:
	if _busy: return
	_busy = true
	_click()
	fade.visible = true
	var tw := create_tween()
	tw.tween_property(fade, "modulate:a", 1.0, 0.8)
	tw.tween_callback(_play_intro_then_start)

## Menu đã tối hẳn → tắt nhạc menu → chiếu cutscene mở đầu (node) → màn đen GameManager → nạp game.
## wood.tscn chỉ bắt đầu nạp SAU cutscene (trong start_game), để cutscene không bị giật vì nạp map song song.
func _play_intro_then_start() -> void:
	AudioManager.stop_music(0.5)
	WorldState.reset()                       # game mới: bỏ tiến trình trong bộ nhớ (file save chưa bị đụng tới)
	await _play_intro_cutscene()
	GameManager.set_fade_alpha(1.0)          # màn đen GameManager (layer 100) che tiếp khi menu bị gỡ
	GameManager.start_game(start_scene)

## Tạo node Cutscene làm con của menu (StoryBook tự gắn vào current_scene = menu), để CutsceneDirector
## chiếu như cảnh trong map, rồi chờ chiếu xong. Lỗi / cảnh bị tắt (enabled = false) → bỏ qua.
func _play_intro_cutscene() -> void:
	if intro_cutscene == "":
		return
	var packed := load(intro_cutscene) as PackedScene
	if packed == null:
		push_warning("MainMenu: không nạp được cutscene mở đầu '%s' → vào thẳng game" % intro_cutscene)
		return
	var node := packed.instantiate()
	var cs := node as Cutscene
	if cs == null:
		push_warning("MainMenu: node gốc của '%s' không phải Cutscene → vào thẳng game" % intro_cutscene)
		node.free()
		return
	cs.play_on_ready = true                  # tự chiếu khi vào cây, không cần trigger_flag
	add_child(cs)
	if cs.is_queued_for_deletion():          # enabled = false
		return
	while true:
		var ended: Node = await EventBus.cutscene_ended
		if ended == cs:
			break
	await get_tree().process_frame           # để CutsceneDirector dọn nốt (HUD, giữ thế giới…)

## Có file save: thêm nút "Chơi tiếp" lên đầu danh sách.
## Không có save (hoặc save hỏng): nút vẫn hiện nhưng mờ, không bấm / chọn được.
func _make_continue_button() -> void:
	btn_continue = btn_start.duplicate() as Button
	btn_continue.name = "Continue"
	(btn_continue.get_node("Label") as Label).text = "Chơi tiếp"
	buttons.add_child(btn_continue)
	buttons.move_child(btn_continue, 0)
	if not SaveManager.is_save_valid():
		btn_continue.disabled = true
		btn_continue.focus_mode = Control.FOCUS_NONE
		btn_continue.mouse_default_cursor_shape = Control.CURSOR_ARROW
		btn_continue.modulate.a = 0.4

## Nạp file save: về đúng trạng thái lúc nghỉ ở checkpoint gần nhất.
func _on_continue() -> void:
	if _busy or btn_continue.disabled: return
	_busy = true
	_click()
	fade.visible = true
	var tw := create_tween()
	tw.tween_property(fade, "modulate:a", 1.0, 0.8)
	tw.tween_callback(_load_save)

## Không await: SaveManager đổi scene nên menu này bị gỡ giữa chừng.
func _load_save() -> void:
	GameManager.set_fade_alpha(1.0)           # màn đen GameManager che tiếp khi menu bị gỡ
	SaveManager.load_game()

func _on_settings() -> void:
	if _busy: return
	_click()
	settings.open()

func _on_settings_closed() -> void:
	_focus_quiet(btn_settings)

func _on_quit() -> void:
	if _busy: return
	_click()
	confirm.visible = true
	confirm.modulate.a = 0.0
	create_tween().tween_property(confirm, "modulate:a", 1.0, 0.18)
	($Screen/QuitConfirm/Panel/Box/Buttons/No as Button).grab_focus()

func _close_confirm() -> void:
	_click()
	confirm.visible = false
	_focus_quiet(btn_quit)

func _unhandled_input(event: InputEvent) -> void:
	if not event.is_action_pressed("ui_cancel") or _busy or settings.visible:
		return
	get_viewport().set_input_as_handled()
	if confirm.visible:
		_close_confirm()
	else:
		_on_quit()

func _click() -> void:
	_play(click_sound)

func _play(s: AudioStream) -> void:
	if s == null: return
	sfx.stream = s
	sfx.play()

## Chuyển focus bằng code mà không kêu hover (để tiếng click vừa phát không bị cắt).
func _focus_quiet(btn: Control) -> void:
	_quiet_focus = true
	btn.grab_focus()
	_quiet_focus = false

## Nhạc menu phải lặp. File .import đang để loop=false nên bật loop trên bản sao (không sửa file gốc).
func _looped(s: AudioStream) -> AudioStream:
	if s == null:
		return null
	var dup := s.duplicate() as AudioStream
	if dup is AudioStreamMP3:
		(dup as AudioStreamMP3).loop = true
	elif dup is AudioStreamOggVorbis:
		(dup as AudioStreamOggVorbis).loop = true
	elif dup is AudioStreamWAV:
		(dup as AudioStreamWAV).loop_mode = AudioStreamWAV.LOOP_FORWARD
	return dup if dup else s
