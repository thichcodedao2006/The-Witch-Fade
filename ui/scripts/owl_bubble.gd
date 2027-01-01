## Bong bóng thoại ngắn trên đầu cú. Không khóa điều khiển, không dừng game.
## Hai kiểu câu:
##   say(text)         — câu nhắc: hiện vài giây theo độ dài rồi tự tắt, nhiều câu thì xếp hàng.
##   show_prompt(text) — câu hướng dẫn: hiện tới khi hide_prompt() hoặc show_prompt() câu khác.
##                       Câu nhắc đang chờ sẽ hiện sau khi câu hướng dẫn tắt.
## Trong chữ dùng được [key]Chuột trái[/key] (icon chuột), [key]Caps Lock[/key] (ô phím)
## và [hl]…[/hl] (chữ nhấn mạnh), giống khung hướng dẫn của cú.
extends Control
class_name TWFOwlBubble

const BOX := preload("res://assets/ui/Man_01_HUD/08_BongBongCu/OwlBubble_Box.png")
const TAIL := preload("res://assets/ui/Man_01_HUD/08_BongBongCu/OwlBubble_Tail.png")
const FONT := preload("res://ui/theme/font_body_fira_600.tres")
const FONT_BOLD := preload("res://ui/theme/font_body_fira_700.tres")
const FONT_SIZE := 26
const ICON_SIZE := 34        # cao của icon chuột trong dòng chữ
const TEXT_COLOR := Color("#2b1e15")
## [hl] trên nền giấy sáng: xanh lá đậm (màu ngọc của khung tutorial bị chìm trên nền này).
const HL_COLOR := "#1E6B4E"
const EDGE := 24.0           # cách mép màn hình
const BOX_BOTTOM := -28.0    # đuôi cao 36, chồng lên khung 8

## Điểm chóp đuôi so với gốc của cú (m).
@export var world_offset := Vector3(0, 1.2, 0)
@export var max_text_width := 420.0
@export var min_seconds := 2.5
@export var seconds_per_char := 0.06

## HudBinder gán: trả về false thì bong bóng tạm ẩn và ngừng đếm giờ.
var can_show: Callable
## Người nói. Trống = cú.
var speaker: Node3D
var _queue: Array[String] = []
var _time_left := 0.0
## Câu hướng dẫn đang giữ ("" = không có).
var _prompt := ""
## Câu đang nằm trong khung (để không dựng lại chữ mỗi frame).
var _current := ""
var _panel: PanelContainer
var _label: RichTextLabel
var _tween: Tween

func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	texture_filter = TEXTURE_FILTER_NEAREST
	visible = false

	var style := StyleBoxTexture.new()
	style.texture = BOX
	style.texture_margin_left = 32
	style.texture_margin_top = 28
	style.texture_margin_right = 20
	style.texture_margin_bottom = 20
	style.content_margin_left = 34
	style.content_margin_top = 18
	style.content_margin_right = 26
	style.content_margin_bottom = 20

	_panel = PanelContainer.new()
	_panel.mouse_filter = MOUSE_FILTER_IGNORE
	_panel.custom_minimum_size = Vector2(132, 0)
	_panel.add_theme_stylebox_override("panel", style)
	add_child(_panel)

	_label = RichTextLabel.new()
	_label.mouse_filter = MOUSE_FILTER_IGNORE
	_label.texture_filter = TEXTURE_FILTER_LINEAR
	_label.bbcode_enabled = true
	_label.fit_content = true
	_label.scroll_active = false
	_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_label.add_theme_font_override("normal_font", FONT)
	_label.add_theme_font_override("bold_font", FONT_BOLD)
	_label.add_theme_font_size_override("normal_font_size", FONT_SIZE)
	_label.add_theme_font_size_override("bold_font_size", FONT_SIZE)
	_label.add_theme_color_override("default_color", TEXT_COLOR)
	_label.add_theme_color_override("font_shadow_color", Color.TRANSPARENT)
	_label.add_theme_constant_override("outline_size", 0)
	_panel.add_child(_label)

	var tail := TextureRect.new()
	tail.texture = TAIL
	tail.mouse_filter = MOUSE_FILTER_IGNORE
	tail.position = Vector2(-22, -36)
	add_child(tail)

func say(text: String) -> void:
	if text == "" or _queue.has(text) or (_time_left > 0.0 and _current == text):
		return
	_queue.append(text)

## Câu hướng dẫn: giữ nguyên tới khi hide_prompt() (hoặc show_prompt câu khác).
func show_prompt(text: String) -> void:
	_prompt = text

func hide_prompt() -> void:
	if _prompt == "":
		return
	_prompt = ""
	if _current != "" and _time_left <= 0.0:   # khung đang hiện câu hướng dẫn
		_current = ""
		_fade_out()

func clear() -> void:
	_queue.clear()
	_prompt = ""
	_current = ""
	_time_left = 0.0
	_kill_tween()
	visible = false

func _process(delta: float) -> void:
	if _prompt == "" and _time_left <= 0.0 and _queue.is_empty():
		return
	var owl := speaker if speaker else get_tree().get_first_node_in_group(&"companion") as Node3D
	var cam := get_viewport().get_camera_3d()
	if owl == null or cam == null or not owl.is_visible_in_tree() \
			or (can_show.is_valid() and not can_show.call()):
		visible = false
		return
	if _prompt != "":
		if _current != _prompt or _time_left > 0.0:
			_time_left = 0.0                    # câu nhắc đang chạy dở nhường chỗ
			_display(_prompt)
		visible = true
		_follow(cam, owl.global_position + world_offset)
		return
	if _time_left <= 0.0:
		_show_next()
	visible = true
	_follow(cam, owl.global_position + world_offset)
	_time_left -= delta
	if _time_left <= 0.0:
		_fade_out()

func _show_next() -> void:
	var text: String = _queue.pop_front()
	_time_left = maxf(min_seconds, _plain(text).length() * seconds_per_char)
	_display(text)

func _display(text: String) -> void:
	_current = text
	_label.custom_minimum_size.x = minf(ceilf(_measure(text)) + 2.0, max_text_width)
	_set_rich(text)
	_kill_tween()
	modulate.a = 1.0
	scale = Vector2(0.3, 0.3)
	_tween = create_tween()
	_tween.tween_property(self, "scale", Vector2.ONE, 0.22) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

## Hết giờ: còn câu sau thì hiện luôn, không thì mờ dần.
func _fade_out() -> void:
	if not _queue.is_empty() or _prompt != "":
		return
	_current = ""
	_kill_tween()
	_tween = create_tween()
	_tween.tween_property(self, "modulate:a", 0.0, 0.25)
	_tween.tween_callback(hide)

func _kill_tween() -> void:
	if _tween and _tween.is_valid():
		_tween.kill()
	_tween = null

# ---------------------------------------------------------------- chữ

## Dựng nội dung: [key]Chuột trái[/key] → icon chuột; [key]X[/key] khác → ô phím; [hl] → chữ đậm.
func _set_rich(text: String) -> void:
	_label.clear()
	_label.push_paragraph(HORIZONTAL_ALIGNMENT_CENTER)
	var pos := 0
	while pos < text.length():
		var s := text.find("[key]", pos)
		var e := text.find("[/key]", s + 5) if s != -1 else -1
		if s == -1 or e == -1:
			_label.append_text(_hl(text.substr(pos)))
			break
		_label.append_text(_hl(text.substr(pos, s - pos)))
		var tag := text.substr(s + 5, e - s - 5).strip_edges()
		if tag == "Chuột trái":
			_label.add_image(TutorialOverlay.LMB_TEX, 0, ICON_SIZE, Color.WHITE, INLINE_ALIGNMENT_CENTER)
		else:
			_label.append_text("[b][bgcolor=%s][color=%s] %s [/color][/bgcolor][/b]"
				% [TutorialOverlay.KEY_BG, TutorialOverlay.KEY_COLOR, tag])
		pos = e + 6
	_label.pop()

func _hl(s: String) -> String:
	return s.replace("[hl]", "[b][color=%s]" % HL_COLOR).replace("[/hl]", "[/color][/b]")

## Bề ngang một dòng (chưa xuống dòng) để thu khung ôm sát câu ngắn.
func _measure(text: String) -> float:
	var w := 0.0
	var rest := ""
	var pos := 0
	while pos < text.length():
		var s := text.find("[key]", pos)
		var e := text.find("[/key]", s + 5) if s != -1 else -1
		if s == -1 or e == -1:
			rest += text.substr(pos)
			break
		rest += text.substr(pos, s - pos)
		var tag := text.substr(s + 5, e - s - 5).strip_edges()
		if tag == "Chuột trái":
			w += ICON_SIZE + 4.0
		else:
			w += FONT_BOLD.get_string_size(" %s " % tag, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE).x
		pos = e + 6
	rest = rest.replace("[hl]", "").replace("[/hl]", "")
	return w + FONT_BOLD.get_string_size(rest, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE).x

## Chữ thuần (bỏ thẻ) để tính thời gian đọc.
func _plain(text: String) -> String:
	return text.replace("[key]", "").replace("[/key]", "").replace("[hl]", "").replace("[/hl]", "")

## Gốc của Control = chóp đuôi, nên phóng to / thu nhỏ từ phía cú.
func _follow(cam: Camera3D, world_pos: Vector3) -> void:
	var parent := get_parent() as Control
	_panel.reset_size()        # ôm sát chữ sau khi xuống dòng
	var box := _panel.size
	var tip := TWFUI.screen_to_local(parent, cam.unproject_position(world_pos))
	tip.x = clampf(tip.x, EDGE + 62.0, parent.size.x - EDGE - 62.0)
	tip.y = maxf(tip.y, box.y - BOX_BOTTOM + EDGE)
	position = tip
	var left := clampf(tip.x - box.x * 0.5, EDGE, maxf(EDGE, parent.size.x - EDGE - box.x))
	_panel.position = Vector2(left - tip.x, BOX_BOTTOM - box.y)
