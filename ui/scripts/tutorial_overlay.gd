## Màn hướng dẫn: một KHUNG SÁNG hình chữ nhật nằm trên HUD / Sổ phù thủy, trượt (Tween) tới
## phần đang được giới thiệu; xung quanh khung là 4 dải tối che phần còn lại. Khung thoại con cú
## đặt cạnh khung sáng. Không dùng shader, không tự vẽ mỗi frame.
## Dùng: TutorialTrigger / BookTutorialTrigger, hoặc
##   var o := TutorialOverlay.new(); o.sequence = seq; add_child(o); await o.finished
## Trong lúc chiếu: giữ thế giới, người chơi bất tử và không điều khiển được, chặn mọi phím / chuột.
## Nhấp chuột / Space / Enter / F: hiện hết chữ → sang bước sau. Giữ ESC: bỏ qua cả chuỗi.
class_name TutorialOverlay
extends CanvasLayer
const _FONT_BOLD := preload("res://ui/theme/font_body_fira_700.tres")

signal finished

const THEME_PATH := "res://ui/theme/twf_theme.tres"
const KEYCAP_TEX := preload("res://assets/ui/01_HUD/06_TuongTac/HUD_Keycap.png")
const LMB_TEX := preload("res://assets/ui/Man_01_HUD/03_ThanhKyNang/SB_Key_LMB.png")
## Phím bấm [key]…[/key] và thông tin quan trọng [hl]…[/hl].
const KEY_COLOR := "#FFD34D"
const KEY_BG := "#4A3416"
const HL_COLOR := "#7FE3D4"
const ADVANCE_KEYS := [KEY_SPACE, KEY_ENTER, KEY_KP_ENTER, KEY_F]
const KEYBOARD_KEY_SET := ["Shift", "Space", "Tab", "Esc", "Ctrl", "Alt", "Enter"]

static var _keycap_cache: Dictionary = {}
static var _rmb_tex_cache: Texture2D = null

## Màn hướng dẫn đang chiếu (null = không có) — để hai chuỗi không chồng lên nhau.
## Phần HUD của bản phím chuột → nút thay thế trên bản cảm ứng.
const TOUCH_TARGETS := {
	"Root/SkillBar/Orb": "TouchControls/Play/Attack",
	"Root/SkillBar/KeyLMB": "TouchControls/Play/Attack",
	"Root/SkillBar/Slot1": "TouchControls/Play/Skill1",
	"Root/SkillBar/Slot2": "TouchControls/Play/Skill2",
	"Root/SkillBar/Slot3": "TouchControls/Play/Skill3",
	"Root/SkillBar/Slot4": "TouchControls/Play/Skill4",
}
static var active: TutorialOverlay = null

@export var sequence: TutorialSequence
@export var dim_color := Color(0.0, 0.0, 0.0, 0.72)
## Viền khung sáng.
@export var frame_color := Color("#FFE7B0")
@export var frame_width := 4
@export var corner_radius := 14
## Thời gian khung sáng trượt sang mục tiêu mới.
@export var move_time := 0.45
@export var chars_per_second := 45.0
@export var talk_fps := 8.0
@export var text_font_size := 25
@export var name_font_size := 23
@export var panel_width := 780.0
@export var portrait_size := 150.0
## Khoảng cách khung thoại tới khung sáng / mép màn hình.
@export var panel_gap := 26.0
@export var screen_margin := 30.0
## In ra Output khung sáng tính được ở mỗi bước (dò lỗi).
@export var debug_log := false

var _root: Control
## Khung sáng (trong suốt, chỉ có viền) — vị trí / kích thước của nó = vùng được chiếu sáng.
var _spot: Panel
var _glow: Panel
## 4 dải tối quanh khung sáng: trên, dưới, trái, phải.
var _shades: Array[ColorRect] = []
var _panel: PanelContainer
var _portrait: TextureRect
var _name: Label
var _text: RichTextLabel
var _hint: Label
var _counter: Label
var _skip: SkipHoldPrompt

## Các bước sẽ chiếu: bỏ những bước chỉ dành cho cảm ứng khi chơi bằng phím chuột.
var _steps: Array[TutorialStep] = []
var _index := -1
var _spot_on := false
var _move_tween: Tween
var _type_tween: Tween
var _pulse_tween: Tween
var _talk_timer: Timer
var _talk_frame := 0
var _typing := false
var _step_time := 0
var _done := false

func _init() -> void:
	layer = 40                                   # trên HUD + Sổ (10) và hộp thoại (30), dưới SkipHoldPrompt (120)
	process_mode = Node.PROCESS_MODE_ALWAYS

func _ready() -> void:
	add_to_group(&"esc_menu_blocker")    # đang hiện hướng dẫn thì Esc không bật menu Cài đặt
	if sequence:
		_steps.assign(sequence.steps.filter(func(s: TutorialStep) -> bool: return not s.touch_only or TWFTouch.is_active()))
	if _steps.is_empty():
		push_warning("TutorialOverlay: chưa có sequence / steps")
		_finish.call_deferred()
		return
	active = self
	_build()
	_hold_game(true)
	_root.modulate.a = 0.0
	create_tween().tween_property(_root, "modulate:a", 1.0, 0.3)
	_skip = SkipHoldPrompt.new()
	_skip.text = "Giữ để bỏ qua hướng dẫn"
	_skip.skipped.connect(_finish)
	add_child(_skip)
	_next()

func _input(event: InputEvent) -> void:
	if _done:
		return
	var k := event as InputEventKey
	var mb := event as InputEventMouseButton
	if k == null and mb == null:
		return
	get_viewport().set_input_as_handled()        # không cho lọt xuống game / sổ (SkipHoldPrompt đọc Input trực tiếp)
	var pressed := false
	if k and k.pressed and not k.echo:
		var code: Key = k.physical_keycode if k.physical_keycode != KEY_NONE else k.keycode
		pressed = code in ADVANCE_KEYS
	elif mb and mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
		pressed = true
	if not pressed or Time.get_ticks_msec() - _step_time < 250:
		return
	if _typing:
		_finish_typing()
	else:
		_next()

# =================== Các bước ===================

func _next() -> void:
	_index += 1
	if _index >= _steps.size():
		_finish()
		return
	var step: TutorialStep = _steps[_index]
	_step_time = Time.get_ticks_msec()
	_counter.text = "%d / %d" % [_index + 1, _steps.size()]
	_hint.text = ("Chạm » " if TWFTouch.is_active() else "Nhấp chuột / Space » ") + ("kết thúc" if _index == _steps.size() - 1 else "tiếp tục")
	var target: Variant = _target_rect(step)
	if debug_log:
		print("[Tutorial] %s bước %d/%d → khung sáng: %s" % [sequence.id, _index + 1, _steps.size(),
			str(target) if target is Rect2 else "KHÔNG CÓ"])
	_show_text(step)
	_move_spot(target)

## Trượt khung sáng tới target (Rect2) hoặc tắt khung (null → cả màn hình tối).
func _move_spot(target: Variant) -> void:
	if _move_tween and _move_tween.is_valid():
		_move_tween.kill()
	_move_tween = create_tween().set_parallel(true).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	if target is Rect2:
		var r: Rect2 = target
		if not _spot_on:
			# Lần đầu / hiện lại: khung bắt đầu to gấp đôi quanh mục tiêu rồi thu về.
			_spot.position = r.get_center() - r.size
			_spot.size = r.size * 2.0
		_spot_on = true
		_spot.visible = true
		_glow.visible = true
		_move_tween.tween_property(_spot, "position", r.position, move_time)
		_move_tween.tween_property(_spot, "size", r.size, move_time)
		_move_tween.tween_property(_spot, "modulate:a", 1.0, move_time * 0.5)
		_move_tween.tween_property(_glow, "modulate:a", 1.0, move_time * 0.5)
	else:
		_spot_on = false
		_move_tween.tween_property(_spot, "modulate:a", 0.0, move_time * 0.3)
		_move_tween.tween_property(_glow, "modulate:a", 0.0, move_time * 0.3)
	_move_tween.chain().tween_callback(_place_panel)
	_layout_shades()
	_place_panel.call_deferred()

func _show_text(step: TutorialStep) -> void:
	_portrait.texture = step.portrait if step.portrait else sequence.portrait
	_name.text = sequence.speaker_name
	_name.visible = sequence.speaker_name.strip_edges() != ""
	if _type_tween and _type_tween.is_valid():
		_type_tween.kill()
	_typing = true
	_hint.modulate.a = 0.0
	_text.visible_ratio = 0.0
	await _set_rich_content(step.touch_text if TWFTouch.is_active() and step.touch_text != "" else step.text)
	if not is_inside_tree() or _done:
		return
	_talk_timer.start()
	var secs := maxf(0.1, _text.get_parsed_text().length() / maxf(chars_per_second, 1.0))
	_type_tween = create_tween()
	_type_tween.tween_property(_text, "visible_ratio", 1.0, secs)
	_type_tween.finished.connect(_finish_typing, CONNECT_ONE_SHOT)

func _finish_typing() -> void:
	if _type_tween and _type_tween.is_valid():
		_type_tween.kill()
	_text.visible_ratio = 1.0
	_typing = false
	_hint.modulate.a = 1.0
	_talk_timer.stop()
	var step: TutorialStep = _steps[_index]
	_portrait.texture = step.portrait if step.portrait else sequence.portrait

func _on_talk_tick() -> void:
	var frames := sequence.talk_frames
	if _typing and not frames.is_empty():
		_talk_frame = (_talk_frame + 1) % frames.size()
		_portrait.texture = frames[_talk_frame]

func _finish() -> void:
	if _done:
		return
	_done = true
	if active == self:
		active = null
	if sequence and sequence.done_flag != "":
		WorldState.set_flag(sequence.done_flag, true)
	if _skip and is_instance_valid(_skip):
		_skip.queue_free()
	if _root:
		var tw := create_tween()
		tw.tween_property(_root, "modulate:a", 0.0, 0.3)
		await tw.finished
	_hold_game(false)
	# Chờ thả nút: nhấp chuột để đóng hướng dẫn không biến thành một đòn đánh.
	await get_tree().create_timer(0.15, true).timeout
	if not DialogManager.is_running() and not CutsceneDirector.is_playing():
		_set_player_controls(true)
	finished.emit()
	queue_free()

# =================== Khung sáng ===================

## 4 dải tối bám theo khung sáng (gọi mỗi khi khung đổi vị trí / cỡ).
func _layout_shades() -> void:
	if _shades.size() < 4:
		return
	var s := _root.size
	_glow.position = _spot.position
	_glow.size = _spot.size
	if not _spot_on:
		_set_shade(0, Rect2(Vector2.ZERO, s))     # không có khung: tối cả màn hình
		for i in range(1, 4):
			_set_shade(i, Rect2())
		return
	var r := Rect2(_spot.position, _spot.size)
	var top := clampf(r.position.y, 0.0, s.y)
	var bottom := clampf(r.end.y, 0.0, s.y)
	var left := clampf(r.position.x, 0.0, s.x)
	var right := clampf(r.end.x, 0.0, s.x)
	_set_shade(0, Rect2(0, 0, s.x, top))                              # trên
	_set_shade(1, Rect2(0, bottom, s.x, s.y - bottom))                # dưới
	_set_shade(2, Rect2(0, top, left, bottom - top))                  # trái
	_set_shade(3, Rect2(right, top, s.x - right, bottom - top))       # phải

func _set_shade(i: int, r: Rect2) -> void:
	_shades[i].position = r.position
	_shades[i].size = Vector2(maxf(r.size.x, 0.0), maxf(r.size.y, 0.0))

## Hình chữ nhật (toạ độ khung thiết kế 1920×1080 của _root) bao các node của bước, hoặc null.
func _target_rect(step: TutorialStep) -> Variant:
	if step.targets.is_empty():
		return null
	var hud := _find_hud()
	var out := Rect2()
	var found := false
	for path in step.targets:
		var c := _resolve(hud, _touch_target(path))
		if c == null:
			if debug_log:
				print("[Tutorial]   '%s' → KHÔNG THẤY NODE" % path)
			continue
		if not c.is_visible_in_tree() and not step.allow_hidden:
			if debug_log:
				print("[Tutorial]   '%s' đang ẩn → bỏ qua" % path)
			continue
		var xf := _root.get_global_transform().affine_inverse() * _screen_xform(c)
		var a := xf * Vector2.ZERO
		var b := xf * c.size
		var r := Rect2(Vector2(minf(a.x, b.x), minf(a.y, b.y)), (b - a).abs())
		if debug_log:
			print("[Tutorial]   '%s' → %s (%s)" % [path, str(r), c.get_path()])
		out = out.merge(r) if found else r            # Rect2 không so sánh được với null → dùng cờ
		found = true
	if not found:
		return null
	return out.grow(step.padding)

## Chơi bằng cảm ứng: thanh kỹ năng được thay bằng các nút tròn, chiếu vào nút tương ứng.
func _touch_target(path: String) -> String:
	return TOUCH_TARGETS.get(path, path) if TWFTouch.is_active() else path

## Tìm node theo đường dẫn tính từ HUD. Cho phép có node chen giữa: Sổ phù thủy nhấc Left / Right /
## Detail của mỗi trang vào SubViewport uốn cong giấy (…/Skills/CurvedPages/PageWarpViewport/Offset/Right),
## nên phần nào không phải con trực tiếp thì tìm trong các node con cháu.
func _resolve(hud: Node, path: String) -> Control:
	if hud == null:
		return null
	var cur: Node = hud
	for part in path.split("/", false):
		var nxt := cur.get_node_or_null(NodePath(part))
		if nxt == null:
			nxt = cur.find_child(part, true, false)
		if nxt == null:
			return null
		cur = nxt
	return cur as Control

## Transform từ node lên toạ độ màn hình, đi xuyên qua các SubViewport (SubViewportContainer).
func _screen_xform(c: CanvasItem) -> Transform2D:
	var xf := c.get_global_transform_with_canvas()
	var vp := c.get_viewport()
	var guard := 0
	while vp != get_viewport() and vp is SubViewport and guard < 4:
		guard += 1
		var cont := vp.get_parent() as SubViewportContainer
		if cont == null:
			break
		var sc := Vector2.ONE
		var vs := Vector2((vp as SubViewport).size)
		if vs.x > 0.0 and vs.y > 0.0:
			sc = cont.size / vs                     # SubViewport vẽ giãn cho vừa khung chứa
		xf = cont.get_global_transform_with_canvas() * Transform2D(0.0, sc, 0.0, Vector2.ZERO) * xf
		vp = cont.get_viewport()
	return xf

## Đặt khung thoại theo sequence.panel_placement.
func _place_panel() -> void:
	if _panel == null or _done:
		return
	var s := _root.size
	var ps := _panel.get_combined_minimum_size()
	_panel.size = ps
	var m := screen_margin
	var mode := sequence.panel_placement
	var pos := (s - ps) * 0.5                                  # giữa màn hình
	if mode == TutorialSequence.PanelPlacement.AUTO:
		pos.y = s.y * 0.62 - ps.y * 0.5
	if _spot_on:
		var hole := _current_hole()
		if mode == TutorialSequence.PanelPlacement.CENTER:
			if hole.intersects(Rect2(pos, ps)):      # màn hẹp: né sang bên cho khỏi che nút đang chỉ
				pos.x = hole.position.x - panel_gap - ps.x if hole.get_center().x > s.x * 0.5 else hole.end.x + panel_gap
		elif mode == TutorialSequence.PanelPlacement.OPPOSITE_SIDE:
			pos = _pos_opposite(hole, ps, s)
		else:
			pos = _pos_auto(hole, ps, s)
	pos.x = clampf(pos.x, m, maxf(m, s.x - ps.x - m))
	pos.y = clampf(pos.y, m, maxf(m, s.y - ps.y - m))
	_panel.position = pos

## Vùng sáng đang nhắm tới (khung còn đang trượt thì lấy đích đến để khung thoại không nhảy theo).
func _current_hole() -> Rect2:
	var hole := Rect2(_spot.position, _spot.size)
	if _move_tween and _move_tween.is_valid() and _move_tween.is_running():
		var t: Variant = _target_rect(_steps[_index])
		if t is Rect2:
			hole = t
	return hole

## Như cũ: dưới → trên → phải → trái.
func _pos_auto(hole: Rect2, ps: Vector2, s: Vector2) -> Vector2:
	var m := screen_margin
	var below := hole.end.y + panel_gap
	var above := hole.position.y - panel_gap - ps.y
	var cx := hole.get_center().x - ps.x * 0.5
	if below + ps.y <= s.y - m:
		return Vector2(cx, below)
	if above >= m:
		return Vector2(cx, above)
	if hole.end.x + panel_gap + ps.x <= s.x - m:
		return Vector2(hole.end.x + panel_gap, hole.get_center().y - ps.y * 0.5)
	return Vector2(hole.position.x - panel_gap - ps.x, hole.get_center().y - ps.y * 0.5)

## Khung sáng lệch bên nào thì khung thoại sang bên kia, căn giữa phần trống còn lại.
## Cả hai bên đều không đủ chỗ (khung sáng quá rộng) → quay về cách AUTO.
func _pos_opposite(hole: Rect2, ps: Vector2, s: Vector2) -> Vector2:
	var m := screen_margin
	var lo: float
	var hi: float
	if hole.get_center().x < s.x * 0.5:
		lo = hole.end.x + panel_gap
		hi = s.x - m
	else:
		lo = m
		hi = hole.position.x - panel_gap
	if hi - lo < ps.x:
		return _pos_auto(hole, ps, s)
	return Vector2(lo + (hi - lo - ps.x) * 0.5, hole.get_center().y - ps.y * 0.5)

# =================== Dựng giao diện ===================

func _build() -> void:
	# Dựng theo khung thiết kế 1920×1080 rồi thu phóng như HUD (viewport thật chỉ 480×270).
	_root = Control.new()
	_root.name = "Tutorial"
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if ResourceLoader.exists(THEME_PATH):
		_root.theme = load(THEME_PATH)
	add_child(_root)
	_fit()
	get_viewport().size_changed.connect(_fit)

	for i in 4:
		var sh := ColorRect.new()
		sh.color = dim_color
		sh.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_root.add_child(sh)
		_shades.append(sh)

	# Quầng sáng mềm bên ngoài khung (viền dày, mờ dần ra ngoài).
	_glow = Panel.new()
	_glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var gs := StyleBoxFlat.new()
	gs.draw_center = false
	gs.set_border_width_all(14)
	gs.border_color = Color(frame_color, 0.35)
	gs.border_blend = true
	gs.set_corner_radius_all(corner_radius + 10)
	gs.set_expand_margin_all(12)
	_glow.add_theme_stylebox_override("panel", gs)
	_glow.visible = false
	_glow.modulate.a = 0.0
	_root.add_child(_glow)

	_spot = Panel.new()
	_spot.name = "Spotlight"
	_spot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var fs := StyleBoxFlat.new()
	fs.draw_center = false
	fs.set_border_width_all(frame_width)
	fs.border_color = frame_color
	fs.set_corner_radius_all(corner_radius)
	_spot.add_theme_stylebox_override("panel", fs)
	_spot.visible = false
	_spot.modulate.a = 0.0
	_spot.item_rect_changed.connect(_layout_shades)
	_root.add_child(_spot)
	# Viền nhấp nháy nhẹ.
	_pulse_tween = create_tween().set_loops()
	_pulse_tween.tween_property(_glow, "self_modulate:a", 0.35, 0.6).set_trans(Tween.TRANS_SINE)
	_pulse_tween.tween_property(_glow, "self_modulate:a", 1.0, 0.6).set_trans(Tween.TRANS_SINE)

	_talk_timer = Timer.new()
	_talk_timer.wait_time = 1.0 / maxf(talk_fps, 1.0)
	_talk_timer.process_mode = Node.PROCESS_MODE_ALWAYS
	_talk_timer.timeout.connect(_on_talk_tick)
	add_child(_talk_timer)

	_panel = PanelContainer.new()
	_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var ps := StyleBoxFlat.new()
	ps.bg_color = Color(0.07, 0.05, 0.035, 0.95)
	ps.set_border_width_all(2)
	ps.border_color = Color(frame_color, 0.8)
	ps.set_corner_radius_all(14)
	ps.set_content_margin_all(20)
	ps.shadow_color = Color(0, 0, 0, 0.5)
	ps.shadow_size = 12
	_panel.add_theme_stylebox_override("panel", ps)
	_root.add_child(_panel)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 20)
	_panel.add_child(row)

	_portrait = TextureRect.new()
	_portrait.custom_minimum_size = Vector2(portrait_size, portrait_size)
	_portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_portrait.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(_portrait)

	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 8)
	col.custom_minimum_size.x = panel_width - portrait_size - 60.0
	row.add_child(col)

	_name = Label.new()
	_name.add_theme_font_size_override("font_size", name_font_size)
	_name.add_theme_color_override("font_color", frame_color)
	col.add_child(_name)

	_text = RichTextLabel.new()
	_text.bbcode_enabled = true
	_text.fit_content = true
	_text.scroll_active = false
	_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_text.custom_minimum_size.x = col.custom_minimum_size.x
	_text.add_theme_font_size_override("normal_font_size", text_font_size)
	_text.add_theme_font_size_override("bold_font_size", text_font_size)
	_text.add_theme_color_override("default_color", Color("#F1EADB"))
	_text.add_theme_constant_override("line_separation", 6)
	col.add_child(_text)
	# Chữ đậm cho [key] / [hl]: theme không có font đậm riêng thì làm đậm từ font thường.
	var base_font := _text.get_theme_font("normal_font")
	if base_font:
		_text.add_theme_font_override("bold_font", _FONT_BOLD)

	var foot := HBoxContainer.new()
	col.add_child(foot)
	_counter = Label.new()
	_counter.add_theme_font_size_override("font_size", 17)
	_counter.add_theme_font_override("font", _FONT_BOLD)
	_counter.add_theme_color_override("font_color", Color(1, 1, 1, 0.45))
	foot.add_child(_counter)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	foot.add_child(spacer)
	_hint = Label.new()
	_hint.add_theme_font_size_override("font_size", 17)
	_hint.add_theme_font_override("font", _FONT_BOLD)
	_hint.add_theme_color_override("font_color", frame_color)
	foot.add_child(_hint)
	_layout_shades()

## [key]…[/key] → ô phím vàng đậm; [hl]…[/hl] → chữ xanh ngọc đậm (fallback thuần BBCode).
static func format_text(s: String) -> String:
	s = s.replace("[key]", "[b][bgcolor=%s][color=%s] " % [KEY_BG, KEY_COLOR])
	s = s.replace("[/key]", " [/color][/bgcolor][/b]")
	s = s.replace("[hl]", "[b][color=%s]" % HL_COLOR)
	s = s.replace("[/hl]", "[/color][/b]")
	return s

static func _format_hl(s: String) -> String:
	s = s.replace("[hl]", "[b][color=%s]" % HL_COLOR)
	s = s.replace("[/hl]", "[/color][/b]")
	return s

static func _get_rmb_tex() -> Texture2D:
	if _rmb_tex_cache != null:
		return _rmb_tex_cache
	var img := LMB_TEX.get_image()
	if img:
		var flipped := img.duplicate() as Image
		flipped.flip_x()
		_rmb_tex_cache = ImageTexture.create_from_image(flipped)
	else:
		_rmb_tex_cache = LMB_TEX
	return _rmb_tex_cache

static func _is_keyboard_key(label: String) -> bool:
	return label.length() <= 2 or label in KEYBOARD_KEY_SET

func _set_rich_content(raw_text: String) -> void:
	_text.clear()
	var pos := 0
	while pos < raw_text.length():
		var start := raw_text.find("[key]", pos)
		if start == -1:
			_text.append_text(_format_hl(raw_text.substr(pos)))
			break
		if start > pos:
			_text.append_text(_format_hl(raw_text.substr(pos, start - pos)))
		var end := raw_text.find("[/key]", start + 5)
		if end == -1:
			_text.append_text(_format_hl(raw_text.substr(start)))
			break
		var tag := raw_text.substr(start + 5, end - (start + 5)).strip_edges()
		await _append_key_token(tag)
		pos = end + 6

func _append_key_token(tag: String) -> void:
	match tag:
		"Chuột trái":
			_text.add_image(LMB_TEX, 34, 34, Color.WHITE, INLINE_ALIGNMENT_CENTER)
		"Chuột phải":
			_text.add_image(_get_rmb_tex(), 34, 34, Color.WHITE, INLINE_ALIGNMENT_CENTER)
		"Giữ chuột trái":
			_text.append_text("[b][color=%s]Giữ [/color][/b]" % KEY_COLOR)
			_text.add_image(LMB_TEX, 34, 34, Color.WHITE, INLINE_ALIGNMENT_CENTER)
		"Kéo":
			if not TWFTouch.is_active():
				_text.add_image(LMB_TEX, 34, 34, Color.WHITE, INLINE_ALIGNMENT_CENTER)
			_text.append_text("[b][color=%s] Kéo[/color][/b]" % KEY_COLOR)
		_:
			if _is_keyboard_key(tag):
				var tex := await _get_keycap_tex(tag)
				if tex:
					_text.add_image(tex, 0, 0, Color.WHITE, INLINE_ALIGNMENT_CENTER)
				else:
					_text.append_text("[b][bgcolor=%s][color=%s] %s [/color][/bgcolor][/b]" % [KEY_BG, KEY_COLOR, tag])
			else:
				_text.append_text("[b][bgcolor=%s][color=%s] %s [/color][/bgcolor][/b]" % [KEY_BG, KEY_COLOR, tag])

func _get_keycap_tex(label: String) -> Texture2D:
	if _keycap_cache.has(label):
		return _keycap_cache[label] as Texture2D
	if not is_inside_tree():
		return null
	var w := 36 if label.length() == 1 else maxi(52, label.length() * 14 + 22)
	var h := 36
	var vp := SubViewport.new()
	vp.size = Vector2i(w, h)
	vp.transparent_bg = true
	vp.disable_3d = true
	vp.gui_disable_input = true
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE

	var bg := NinePatchRect.new()
	bg.texture = KEYCAP_TEX
	bg.patch_margin_left = 10
	bg.patch_margin_top = 10
	bg.patch_margin_right = 10
	bg.patch_margin_bottom = 10
	bg.size = Vector2(w, h)
	vp.add_child(bg)

	var lbl := Label.new()
	lbl.text = label
	lbl.size = Vector2(w, h - 3)
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl.add_theme_font_size_override("font_size", 20 if label.length() <= 2 else 17)
	lbl.add_theme_color_override("font_color", Color("#FFE7B0"))
	var bold_f := _text.get_theme_font("bold_font")
	if bold_f:
		lbl.add_theme_font_override("font", bold_f)
	vp.add_child(lbl)

	add_child(vp)
	await RenderingServer.frame_post_draw
	var img := vp.get_texture().get_image()
	vp.queue_free()
	if img == null or img.is_empty():
		return null
	var tex := ImageTexture.create_from_image(img)
	_keycap_cache[label] = tex
	return tex

# =================== Nội bộ ===================

func _hold_game(on: bool) -> void:
	if on:
		CutsceneDirector.hold_world(self)
		CutsceneDirector.protect_player(self)
		_set_player_controls(false)
		EventBus.interact_prompt_hidden.emit()
	else:
		CutsceneDirector.release_world(self)
		CutsceneDirector.unprotect_player(self)

func _set_player_controls(on: bool) -> void:
	var p := get_tree().get_first_node_in_group(Constants.Groups.PLAYER)
	if p and p.has_method("set_controls_enabled"):
		p.set_controls_enabled(on)

func _find_hud() -> TWFHud:
	for n in get_tree().root.find_children("*", "", true, false):
		if n is TWFHud:
			return n
	return null

func _fit() -> void:
	if _root:
		TWFUI.fit_control(_root, TWFUI.screen_size(self))
		_layout_shades()
		_place_panel()
