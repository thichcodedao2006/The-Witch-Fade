## Màn hình chờ khi nạp map (Bắt đầu chơi): nền tối, chữ "Đang tải", thanh tiến độ + dòng cho biết đang làm gì.
## Tự dựng giao diện bằng code (như SkipHoldPrompt), chạy cả khi game pause, sống qua lúc đổi scene
## (GameManager giữ nó làm con).
## Dùng:  var ls := LoadingScreen.new(); add_child(ls)
##        ls.set_status("Đang nạp bản đồ…"); ls.set_progress(0.4)
##        ls.follow_prewarm(0.8, 1.0)   # lấy tiến độ từ ShaderPrewarm.progress, quy về đoạn 0.8..1.0
##        await ls.finish()            # chạy đầy thanh, mờ đi rồi tự xoá
class_name LoadingScreen
extends CanvasLayer

const THEME_PATH := "res://ui/theme/twf_theme.tres"
const _FONT_TITLE := preload("res://ui/theme/font_title_cormorant_sc_bold.tres")
const _FONT_BODY := preload("res://ui/theme/font_body_fira_600.tres")
const GOLD := Color("#FFE7B0")
const DIM := Color("#E4D6A9")
## Nền động (hoàng hôn, lâu đài) dùng lại từ màn loading mới; chỉ lấy phần World + Vignette.
const BG_SCENE_PATH := "res://ui/scenes/loading/loading_screen.tscn"

## Thanh chạy theo tiến độ thật nhưng mượt (tốc độ tối đa mỗi giây).
@export var fill_speed := 1.2

var _target := 0.0
var _shown := 0.0
var _prewarm_range := Vector2(-1.0, -1.0)
var _screen: Control
var _bar: Bar
var _status: Label
var _percent: Label
var _dots_t := 0.0
var _title: Label
var _bg: Control

## Thanh ngang: rãnh tối + viền mờ, phần đã tải màu vàng nhạt, đầu thanh có chấm sáng.
class Bar extends Control:
	var value := 0.0:
		set(v):
			if not is_equal_approx(v, value):
				value = v
				queue_redraw()
	func _draw() -> void:
		var h := size.y
		var r := Rect2(Vector2.ZERO, size)
		draw_rect(r, Color(0, 0, 0, 0.55))
		draw_rect(r, Color(1, 1, 1, 0.22), false, 2.0)
		if value > 0.0:
			var w := (size.x - 6.0) * clampf(value, 0.0, 1.0)
			draw_rect(Rect2(3, 3, w, h - 6.0), Color("#FFE7B0"))
			draw_circle(Vector2(3.0 + w, h * 0.5), h * 0.75, Color(1.0, 0.95, 0.8, 0.35))

func _init() -> void:
	layer = 110                                  # trên màn đen GameManager (100), dưới SkipHoldPrompt (120)
	process_mode = Node.PROCESS_MODE_ALWAYS

func _ready() -> void:
	_build()
	get_viewport().size_changed.connect(_fit)

func set_status(text: String) -> void:
	if _status:
		_status.text = text

## v: 0..1. Không lùi lại.
func set_progress(v: float) -> void:
	_prewarm_range = Vector2(-1.0, -1.0)
	_target = maxf(_target, clampf(v, 0.0, 1.0))

## Trong lúc làm nóng shader: tiến độ = from..to theo ShaderPrewarm.progress.
func follow_prewarm(from: float, to: float) -> void:
	_target = maxf(_target, from)
	_prewarm_range = Vector2(from, to)

## Chạy đầy thanh, nghỉ một chút cho người chơi thấy 100%, mờ đi rồi tự xoá.
func finish() -> void:
	set_progress(1.0)
	set_status("Sẵn sàng")
	var t := 0.0
	while _shown < 0.999 and t < 1.0:
		t += get_process_delta_time()
		await get_tree().process_frame
	await get_tree().create_timer(0.25).timeout
	var tw := create_tween().set_parallel(true)
	tw.tween_property(_screen, "modulate:a", 0.0, 0.35)
	if is_instance_valid(_bg):
		tw.tween_property(_bg, "modulate:a", 0.0, 0.35)
	await tw.finished
	queue_free()

func _process(dt: float) -> void:
	if _prewarm_range.x >= 0.0:
		_target = maxf(_target, lerpf(_prewarm_range.x, _prewarm_range.y, clampf(ShaderPrewarm.progress, 0.0, 1.0)))
	_shown = move_toward(_shown, _target, fill_speed * dt)
	if _bar:
		_bar.value = _shown
		_percent.text = "%d%%" % roundi(_shown * 100.0)
	# "Đang tải" + dấu chấm chạy để biết game không bị treo
	_dots_t += dt
	if _title:
		_title.text = "Đang tải" + ".".repeat(int(_dots_t * 2.5) % 4)

# ------------------------------------------------------------ giao diện
## Gắn tranh nền động phía sau giao diện. Thêm vào CanvasLayer TRƯỚC _screen để vẽ ở dưới.
## Không đặt vào trong _screen, vì scene nền tự fit_control khung 1920×1080, nếu lồng vào sẽ bị thu nhỏ hai lần.
func _build_background() -> void:
	if not ResourceLoader.exists(BG_SCENE_PATH):
		return
	var packed := load(BG_SCENE_PATH) as PackedScene
	if packed == null:
		return
	_bg = packed.instantiate() as Control
	if _bg == null:
		return
	_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_bg)
	# Ẩn UI riêng của scene nền (tên chương, mẹo, thanh, huy hiệu): đã có UI của LoadingScreen.
	# Giữ lại Logo tên game ở góc trên phải.
	var ui := _bg.get_node_or_null("Screen/UI")
	if ui:
		for child in ui.get_children():
			if child is CanvasItem and child.name != "Logo":
				(child as CanvasItem).hide()

func _build() -> void:
	_build_background()

	_screen = Control.new()
	_screen.mouse_filter = Control.MOUSE_FILTER_STOP     # chặn chuột lọt xuống bên dưới
	if ResourceLoader.exists(THEME_PATH):
		_screen.theme = load(THEME_PATH)
	add_child(_screen)

	if _bg == null:                                      # dự phòng: không có tranh thì dùng nền tối như cũ
		var bg := ColorRect.new()
		bg.color = Color("#0b0906")
		bg.set_anchors_preset(Control.PRESET_FULL_RECT)
		bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_screen.add_child(bg)

	var box := VBoxContainer.new()
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_theme_constant_override("separation", 18)
	box.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	box.offset_left = -560.0
	box.offset_right = 560.0
	box.offset_top = -300.0
	box.offset_bottom = -120.0
	_screen.add_child(box)

	_title = Label.new()
	_title.text = "Đang tải"
	_title.add_theme_font_override("font", _FONT_TITLE)
	_title.add_theme_font_size_override("font_size", 56)
	_title.add_theme_color_override("font_color", GOLD)
	box.add_child(_title)

	_bar = Bar.new()
	_bar.custom_minimum_size = Vector2(0, 22)
	_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(_bar)

	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(row)

	_status = Label.new()
	_status.text = "Đang chuẩn bị…"
	_status.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_status.add_theme_font_override("font", _FONT_BODY)
	_status.add_theme_font_size_override("font_size", 26)
	_status.add_theme_color_override("font_color", DIM)
	row.add_child(_status)

	_percent = Label.new()
	_percent.text = "0%"
	_percent.add_theme_font_override("font", _FONT_BODY)
	_percent.add_theme_font_size_override("font_size", 26)
	_percent.add_theme_color_override("font_color", GOLD)
	row.add_child(_percent)
	_fit()

## Khung thiết kế 1920×1080 thu về đúng cửa sổ, giống các UI khác (TWFUI).
func _fit() -> void:
	if _screen:
		TWFUI.fit_control(_screen, TWFUI.screen_size(self))
