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
## Video cutscene mở đầu, chiếu khi bấm "Bắt đầu chơi". Video KHÔNG nằm trong project: tải ngầm từ
## intro_video_url, hoặc nạp từ thư mục ngoài (xem _video_dir()). Không có video thì vào thẳng game như cũ.
## File .ogv (Theora) có sẵn tiếng bên trong: VideoStreamPlayer phát cả hình lẫn tiếng.
@export var intro_video_file := "cutscene.ogv"
## (Tuỳ chọn) Tiếng tách riêng (.ogg Vorbis), phát bằng AudioStreamPlayer, hình đồng bộ theo tiếng.
## Chỉ dùng nếu tiếng trong video bị đứt khi khung hình giật. Trống: dùng tiếng có sẵn trong video.
@export var intro_audio_file := ""
## Thư mục video khi chạy trong editor (đường dẫn tuyệt đối). Trống: <thư mục project>/videos.
## Bản build luôn đọc <thư mục chứa file .exe>/videos.
@export_global_dir var editor_video_dir := ""
## Cho phép giữ Esc để bỏ qua video.
@export var intro_skippable := true
## Giữ Esc bao lâu (giây) thì bỏ qua video.
@export var intro_skip_hold := 1.0
## Bus âm thanh của video (bus "Music" để thanh âm lượng nhạc trong Cài đặt chỉnh được).
@export var intro_bus := &"Music"
## Link tải video mở đầu (.ogv). Bấm "Trò chơi mới" mới tải (vào user://videos/), các lần sau dùng lại bản đã tải.
## Đổi link (bản mới) thì tự tải lại. Ưu tiên bản tải về; chưa có thì dùng intro_video_file ở thư mục ngoài.
## Trống: không tải, chỉ dùng thư mục ngoài.
@export var intro_video_url := "https://res.cloudinary.com/dqehmxzq6/video/upload/v1796900644/cutscene_new.ogv"
## Video chưa có: tải và chờ tối đa chừng ấy giây (thanh tải hiện ở đáy màn đen).
## Hết giờ thì vào game không có video. 0 = không chờ.
@export var intro_download_wait := 60.0
## Bản build Web: bấm "Bắt đầu chơi" thì bỏ qua tải + chiếu video mở đầu, nạp thẳng start_scene (wood).
## Bản export lên trình duyệt (feature "web") cũng tự bỏ qua video, kể cả khi ô này tắt.
@export var web_build := false

const VIDEO_CACHE_DIR := "user://videos"
## Node tải nằm dưới root (không thuộc menu) → vào game rồi vẫn tải tiếp, lần sau mở game có sẵn.
const DOWNLOADER_NAME := "IntroVideoDownloader"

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
## Tải video ngầm + thanh "Đang tải dữ liệu game…".
var _dl: VideoDownloader
var _dl_seen := false
var _load_layer: CanvasLayer
var _load_box: Control
var _load_label: Label
var _load_percent: Label
var _load_bar: ProgressBar
var _load_closing := false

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
	AudioManager.play_music(menu_music)       # vào game thì AreaAudio của map tự chuyển bài
	_intro()

func _process(dt: float) -> void:
	_t += dt
	if is_instance_valid(_dl) and _dl.is_inside_tree():
		_dl_seen = true
	_update_loading_bar()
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
	tw.tween_callback(func(): fade.visible = false; (btn_continue if btn_continue and not btn_continue.disabled else btn_start).grab_focus())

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
	if on and not _busy:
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

func _begin_new_game() -> void:
	WorldState.reset()                      # game mới: bỏ tiến trình trong bộ nhớ (file save chưa bị đụng tới)
	GameManager.start_game(start_scene)

## Menu đã tối hẳn → tắt nhạc menu → (tải) chiếu video → màn đen GameManager → nạp game.
## wood.tscn chỉ bắt đầu nạp SAU video (trong start_game), để video không bị giật vì nạp map song song.
func _play_intro_then_start() -> void:
	AudioManager.stop_music(0.5)
	if _skip_intro():                        # Web: không tải / chiếu video, vào thẳng map (vẫn nạp dưới màn đen)
		GameManager.set_fade_alpha(1.0)
		_begin_new_game()
		return
	_start_video_download()                  # chưa có video → bắt đầu tải, hiện thanh tải trên màn đen
	await _wait_for_download()
	if is_instance_valid(_load_layer):
		_load_closing = true                  # ẩn thanh tải trước khi chiếu video / vào game
		_load_layer.visible = false
	var video := _load_intro_video()
	if video:
		await _play_intro_video(video, _load_intro_audio())
	GameManager.set_fade_alpha(1.0)          # màn đen GameManager (layer 100) che tiếp khi menu bị gỡ
	_begin_new_game()

## Bỏ qua video mở đầu khi bật web_build hoặc đang chạy bản export Web.
func _skip_intro() -> bool:
	return web_build or OS.has_feature("web")

## Phát video toàn màn hình trên mọi lớp (layer 110 > màn đen 100), giữ đúng tỉ lệ, có viền đen.
## Tiếng phát riêng (intro_audio); hình chạy nhanh hơn tiếng thì tạm dừng hình cho tiếng đuổi kịp.
func _play_intro_video(intro_video: VideoStream, intro_audio: AudioStream) -> void:
	var layer := CanvasLayer.new()
	layer.layer = 110
	add_child(layer)

	var bg := ColorRect.new()
	bg.color = Color.BLACK
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(bg)

	var box := AspectRatioContainer.new()
	box.set_anchors_preset(Control.PRESET_FULL_RECT)
	box.stretch_mode = AspectRatioContainer.STRETCH_FIT
	box.ratio = 16.0 / 9.0
	layer.add_child(box)

	var vp := VideoStreamPlayer.new()
	vp.stream = intro_video
	vp.expand = true
	vp.bus = intro_bus
	# Project để lọc texture mặc định = Nearest (pixel art) → video phóng to bị răng cưa, mờ nhòe.
	vp.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	box.add_child(vp)

	var audio: AudioStreamPlayer = null
	if intro_audio:
		audio = AudioStreamPlayer.new()
		audio.stream = intro_audio
		audio.bus = intro_bus
		layer.add_child(audio)

	var skip := {"on": false}
	var prompt: SkipHoldPrompt = null
	if intro_skippable:
		prompt = SkipHoldPrompt.new()
		prompt.hold_time = intro_skip_hold
		prompt.skipped.connect(func(): skip.on = true)
		add_child(prompt)

	vp.play()
	if audio:
		audio.play()

	await get_tree().process_frame           # bỏ qua cú bấm Enter "Bắt đầu" còn sót
	while vp.is_playing():                   # is_playing() vẫn true khi đang paused
		if skip.on:
			break
		if audio and audio.playing:
			var audio_t := audio.get_playback_position() \
					+ AudioServer.get_time_since_last_mix() - AudioServer.get_output_latency()
			vp.paused = vp.stream_position - audio_t > 0.08
		else:
			vp.paused = false
		await get_tree().process_frame

	vp.stop()
	if audio:
		audio.stop()
	if prompt:
		prompt.queue_free()
	layer.queue_free()

## Thư mục chứa video: editor → editor_video_dir (hoặc <project>/videos), bản build → <thư mục .exe>/videos.
func _video_dir() -> String:
	if OS.has_feature("editor"):
		if editor_video_dir != "":
			return editor_video_dir
		return ProjectSettings.globalize_path("res://videos")
	return OS.get_executable_path().get_base_dir().path_join("videos")

## Ưu tiên bản đã tải về (user://videos), không có thì tìm intro_video_file ở thư mục ngoài.
func _load_intro_video() -> VideoStream:
	var path := ""
	var cached := _cached_video_path()
	if cached != "" and VideoDownloader.is_ogg(cached):
		path = cached
	elif intro_video_file != "":
		var local := _video_dir().path_join(intro_video_file)
		if FileAccess.file_exists(local):
			path = local
	if path == "":
		push_warning("MainMenu: chưa có video mở đầu (chưa tải xong, không có trong '%s') → bỏ qua video" % _video_dir())
		return null
	var stream := VideoStreamTheora.new()
	stream.file = path
	return stream

# ---------------------------------------------------------------- tải video ngầm
## File lưu bản tải: <tên file>_<8 ký tự md5 của link>.ogv → đổi link là tên khác → tự tải lại.
func _cached_video_path() -> String:
	if intro_video_url == "":
		return ""
	var base := intro_video_url.get_file().get_basename()
	return VIDEO_CACHE_DIR.path_join("%s_%s.ogv" % [base, intro_video_url.md5_text().substr(0, 8)])

## Downloader đang chạy (của menu này, hoặc còn sót từ lần mở menu trước). Xong / lỗi → null.
func _active_downloader() -> VideoDownloader:
	if not is_instance_valid(_dl):
		_dl = get_tree().root.get_node_or_null(DOWNLOADER_NAME) as VideoDownloader
	if not is_instance_valid(_dl) or _dl.is_queued_for_deletion() or _dl.done:
		return null
	return _dl

func _start_video_download() -> void:
	var path := _cached_video_path()
	if path == "" or VideoDownloader.is_ogg(path):
		return
	if _active_downloader() == null:
		_dl = VideoDownloader.new()
		_dl.name = DOWNLOADER_NAME
		_dl.url = intro_video_url
		_dl.target = path
		get_tree().root.add_child.call_deferred(_dl)
	_build_loading_bar()

## Thanh "Đang tải dữ liệu game…" sát đáy màn hình, nằm trên màn đen (layer 110) nên vẫn thấy khi chờ.
func _build_loading_bar() -> void:
	_load_layer = CanvasLayer.new()
	_load_layer.layer = 110
	add_child(_load_layer)
	var root := Control.new()
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if ResourceLoader.exists(SkipHoldPrompt.THEME_PATH):
		root.theme = load(SkipHoldPrompt.THEME_PATH)
	_load_layer.add_child(root)
	TWFUI.fit_control(root, TWFUI.screen_size(self))
	get_viewport().size_changed.connect(func():
		if is_instance_valid(root):
			TWFUI.fit_control(root, TWFUI.screen_size(self)))

	var box := VBoxContainer.new()
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_theme_constant_override("separation", 8)
	box.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	box.grow_vertical = Control.GROW_DIRECTION_BEGIN
	box.offset_left = 56.0
	box.offset_right = -56.0
	box.offset_top = -96.0
	box.offset_bottom = -40.0
	root.add_child(box)
	_load_box = box

	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(row)
	_load_label = _bar_label("Đang tải dữ liệu game…", HORIZONTAL_ALIGNMENT_LEFT)
	_load_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(_load_label)
	_load_percent = _bar_label("", HORIZONTAL_ALIGNMENT_RIGHT)
	row.add_child(_load_percent)

	_load_bar = ProgressBar.new()
	_load_bar.min_value = 0.0
	_load_bar.max_value = 1.0
	_load_bar.step = 0.0
	_load_bar.show_percentage = false
	_load_bar.custom_minimum_size = Vector2(0, 6)
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0, 0, 0, 0.55)
	var fill := StyleBoxFlat.new()
	fill.bg_color = Color("#FFE7B0")
	_load_bar.add_theme_stylebox_override("background", bg)
	_load_bar.add_theme_stylebox_override("fill", fill)
	box.add_child(_load_bar)

func _bar_label(t: String, align: HorizontalAlignment) -> Label:
	var l := Label.new()
	l.text = t
	l.horizontal_alignment = align
	l.add_theme_font_size_override("font_size", 25)
	l.add_theme_color_override("font_color", Color("#E4D6A9"))
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	l.add_theme_constant_override("outline_size", 6)
	return l

## Gọi mỗi khung: cập nhật %; tải xong (hoặc lỗi) thì đầy thanh rồi mờ dần, gỡ đi.
func _update_loading_bar() -> void:
	if not is_instance_valid(_load_layer) or _load_closing:
		return
	var dl := _active_downloader()
	if dl == null:
		if _dl_started_once():
			_load_bar.value = 1.0
			_load_percent.text = "100%"
		_load_closing = true
		var tw := create_tween()
		tw.tween_interval(0.3)
		tw.tween_property(_load_box, "modulate:a", 0.0, 0.4)
		tw.tween_callback(_load_layer.queue_free)
		return
	var p := dl.progress()
	if p >= 0.0:
		_load_bar.value = p
		_load_percent.text = "%d%%" % int(p * 100.0)
	else:
		# Server không báo dung lượng: chỉ hiện số MB, thanh chạy qua lại.
		_load_bar.value = 0.5 + 0.5 * sin(_t * 3.0)
		_load_percent.text = "%.1f MB" % (dl.get_downloaded_bytes() / 1048576.0)

## Downloader đã vào cây ít nhất 1 khung (tránh coi "chưa kịp add" là "đã xong").
func _dl_started_once() -> bool:
	return _dl_seen

## Video còn đang tải: giữ màn đen, thanh tải hiện ở đáy, chờ tối đa
## intro_download_wait giây. Không có nút bỏ qua ở bước này. Hết giờ / lỗi → vào game không video.
func _wait_for_download() -> void:
	var t := 0.0
	while _active_downloader() != null and t < intro_download_wait:
		await get_tree().process_frame
		t += get_process_delta_time()

## Tải 1 file về target (ghi tạm target.part). Xong và đúng file Ogg (không phải trang HTML báo lỗi)
## mới đổi tên thành target, rồi xoá các bản cũ trong cùng thư mục. Lỗi: xoá .part, lần sau mở game tải lại.
class VideoDownloader extends HTTPRequest:
	var url := ""
	var target := ""
	var done := false

	func _ready() -> void:
		process_mode = Node.PROCESS_MODE_ALWAYS   # game pause / đổi trạng thái vẫn tải tiếp
		use_threads = false
		download_chunk_size = 1 << 20        # 1 MB / khung: tải ở luồng chính mà vẫn nhanh, không giật
		body_size_limit = -1
		timeout = 0.0
		DirAccess.make_dir_recursive_absolute(target.get_base_dir())
		download_file = target + ".part"
		request_completed.connect(_on_completed)
		var err := request(url)
		if err != OK:
			push_warning("MainMenu: không gửi được yêu cầu tải video (%s) → bỏ qua video" % error_string(err))
			_finish()

	## 0..1; −1 khi server không báo dung lượng.
	func progress() -> float:
		var total := get_body_size()
		return float(get_downloaded_bytes()) / total if total > 0 else -1.0

	func _on_completed(result: int, code: int, _headers: PackedStringArray, _body: PackedByteArray) -> void:
		var part := download_file
		if result == RESULT_SUCCESS and code == 200 and is_ogg(part):
			if FileAccess.file_exists(target):
				DirAccess.remove_absolute(target)
			if DirAccess.rename_absolute(part, target) == OK:
				_remove_old()
			else:
				push_warning("MainMenu: không đổi tên được '%s'" % part)
		else:
			push_warning("MainMenu: tải video mở đầu thất bại (result %d, HTTP %d) → lần sau mở game tải lại" % [result, code])
			if FileAccess.file_exists(part):
				DirAccess.remove_absolute(part)
		_finish()

	func _finish() -> void:
		done = true
		queue_free()

	func _remove_old() -> void:
		var dir := target.get_base_dir()
		for f in DirAccess.get_files_at(dir):
			var p := dir.path_join(f)
			if p != target and (f.ends_with(".ogv") or f.ends_with(".part")):
				DirAccess.remove_absolute(p)

	## File tồn tại, đủ lớn và bắt đầu bằng "OggS" (không phải trang HTML / file hỏng).
	static func is_ogg(path: String) -> bool:
		if not FileAccess.file_exists(path):
			return false
		var f := FileAccess.open(path, FileAccess.READ)
		if f == null or f.get_length() < 4096:
			return false
		return f.get_buffer(4).get_string_from_ascii() == "OggS"

func _load_intro_audio() -> AudioStream:
	if intro_audio_file == "":
		return null
	var path := _video_dir().path_join(intro_audio_file)
	if not FileAccess.file_exists(path):
		push_warning("MainMenu: không tìm thấy tiếng video '%s' → chiếu không tiếng" % path)
		return null
	return AudioStreamOggVorbis.load_from_file(path)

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
	btn_settings.grab_focus()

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
	btn_quit.grab_focus()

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
