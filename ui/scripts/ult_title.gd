## Tên chiêu tối thượng hiện trên màn hình lúc đang tung chiêu (vd. Viêm đế lúc tích cầu lửa).
## Dải xéo trượt vào → chữ to đập xuống (phóng từ lớn về, rung nhẹ) → sóng sáng bung ra + gạch chân
## chạy ra, tàn lửa / lá bay lên quanh chữ, quầng sáng sau chữ "thở" → hết giờ thì trượt ra, mờ đi, tự xoá.
## Hai kiểu đặt: CORNER (góc dưới trái / phải, như Viêm đế) và TOP_CENTER (dải ngang giữa phía trên).
## Tự dựng giao diện bằng code (như SkipHoldPrompt). Không phụ thuộc time_scale (hitstop không làm khựng chữ).
## Dùng:  var t := UltTitle.spawn(self, "Viêm đế", "", 2.8)
##        var t := UltTitle.spawn(self, "Rừng Gai Trỗi Dậy", "", 99.0, false, UltTitle.MOC_STYLE)
##        t.dismiss()   # bị huỷ giữa chừng / xong chiêu: rút sớm
class_name UltTitle
extends CanvasLayer

const THEME_PATH := "res://ui/theme/twf_theme.tres"
const _FONT_TITLE := preload("res://ui/theme/font_title_cormorant_sc_heavy.tres")
const _FONT_SUB := preload("res://ui/theme/font_body_fira_700.tres")

enum Place { CORNER, TOP_CENTER }

## Bảng màu hệ Mộc, đặt giữa phía trên, chữ nhỏ hơn Viêm đế.
const MOC_STYLE := {
	place = Place.TOP_CENTER,
	title_size = 96,
	fill_color = Color("#EEFFDC"),
	edge_color = Color("#7FDB55"),
	glow_color = Color(0.35, 0.9, 0.25, 0.3),
	ink_color = Color("#0B2206"),
	shadow_color = Color(0.12, 0.5, 0.08, 0.85),
	sub_color = Color("#B9F28C"),
	ghost_color = Color(0.85, 1.0, 0.65, 0.9),
	ember_from = Color(0.88, 1.0, 0.62, 1.0),
	ember_to = Color(0.25, 0.7, 0.12, 0.0),
	band_dark = Color(0.0, 0.05, 0.0, 0.8),
	band_fade = Color(0.04, 0.2, 0.02, 0.0),
}

@export var place := Place.CORNER
## Chỉ cho CORNER: false = trái dưới, true = phải dưới.
@export var right_side := false
@export var title := "Viêm đế"
## Dòng chữ nhỏ phía trên tên chiêu (trống = không hiện).
@export var subtitle := ""
## Hiện bao lâu (giây) rồi tự rút.
@export var duration := 2.8
@export var title_size := 160
@export var fill_color := Color("#FFF3D6")
@export var edge_color := Color("#FF7A1A")       # gạch chân, viền dải
@export var glow_color := Color(1.0, 0.42, 0.08, 0.32)
@export var ink_color := Color("#2A0600")        # viền chữ
@export var shadow_color := Color(0.85, 0.25, 0.0, 0.85)
@export var sub_color := Color("#FFB45C")
@export var ghost_color := Color(1.0, 0.85, 0.6, 0.9)
@export var ember_from := Color(1.0, 0.9, 0.55, 1.0)
@export var ember_to := Color(1.0, 0.3, 0.0, 0.0)
@export var band_dark := Color(0.05, 0.0, 0.0, 0.82)
@export var band_fade := Color(0.25, 0.04, 0.0, 0.0)

const BAND_H := 270.0                            # cao dải ở cỡ chữ 190 (thu theo title_size)
const BAND_W := 1300.0
const SLANT := 120.0
const MARGIN_X := 70.0
const BOTTOM := 150.0                            # CORNER: khoảng cách đáy dải tới đáy màn hình
const TOP := 70.0                                # TOP_CENTER: khoảng cách đỉnh dải tới đỉnh màn hình

var _screen: Control
var _root: Control                               # mọi thứ của khối chữ (trượt ra khi rút)
var _band: Polygon2D
var _band_lines: Array[Line2D] = []
var _title: Label
var _glow: Label
var _ghost: Label
var _sub: Label
var _rule: ColorRect
var _embers: CPUParticles2D
var _shake := 0.0
var _t := 0.0
var _leaving := false
var _title_base := Vector2.ZERO
var _cx := 960.0                                 # TOP_CENTER: giữa màn hình (toạ độ khung 1920)

## Tạo và hiện ngay. parent: node bất kỳ trong cây (chữ gắn vào current_scene để không mất khi parent bị xoá).
## style: gán thêm thuộc tính trước khi hiện (vd. MOC_STYLE, hoặc {title_size = 140}).
static func spawn(parent: Node, title_text: String, subtitle_text := "", show_time := 2.8, right := false,
		style: Dictionary = {}) -> UltTitle:
	var u := UltTitle.new()
	u.title = title_text
	u.subtitle = subtitle_text
	u.duration = show_time
	u.right_side = right
	for k in style:
		u.set(k, style[k])
	var host: Node = parent.get_tree().current_scene if parent.get_tree().current_scene else parent
	host.add_child(u)
	return u

func _init() -> void:
	layer = 35                                   # trên HUD (10) và hộp thoại (30), dưới chớp trắng ScreenFX (100)
	process_mode = Node.PROCESS_MODE_ALWAYS

func _ready() -> void:
	_build()
	get_viewport().size_changed.connect(_fit)
	_play_in()

## Rút sớm (chiêu bị huỷ / xong).
func dismiss() -> void:
	if _leaving or not is_inside_tree():
		return
	_leaving = true
	var tw := _tween().set_parallel(true).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	if _centered():
		tw.tween_property(_root, "position:y", _root.position.y - 40.0, 0.35)
	else:
		var dx := 80.0 * (1.0 if right_side else -1.0)
		tw.tween_property(_root, "position:x", _root.position.x + dx, 0.35)
	tw.tween_property(_root, "modulate:a", 0.0, 0.35)
	_embers.emitting = false
	await tw.finished
	queue_free()

func _centered() -> bool:
	return place == Place.TOP_CENTER

func _k() -> float:
	return title_size / 190.0

func _band_h() -> float:
	return BAND_H * _k()

func _tween() -> Tween:
	return create_tween().set_ignore_time_scale(true)

func _process(_dt: float) -> void:
	var dt := _real_dt()
	_t += dt
	# rung nhẹ sau cú đập, nhỏ dần
	if _shake > 0.0:
		_shake = maxf(0.0, _shake - dt * 3.2)
		var a := _shake * _shake * 10.0 * _k()
		_title.position = _title_base + Vector2(randf_range(-a, a), randf_range(-a, a))
		_glow.position = _title.position
	# quầng sáng sau chữ "thở"
	var k := 0.75 + 0.25 * sin(_t * 7.0)
	_glow.modulate.a = k * _title.modulate.a   # hiện cùng chữ chính
	if not _leaving and _t >= duration:
		dismiss()

var _last_ms := -1
func _real_dt() -> float:
	var now := Time.get_ticks_msec()
	var dt := 0.0 if _last_ms < 0 else (now - _last_ms) / 1000.0
	_last_ms = now
	return minf(dt, 0.1)

# ------------------------------------------------------------ xuất hiện
func _play_in() -> void:
	var tw := _tween().set_parallel(true).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	_band.modulate.a = 0.0
	tw.tween_property(_band, "modulate:a", 1.0, 0.12)
	_sub.modulate.a = 0.0
	tw.tween_property(_sub, "modulate:a", 1.0, 0.25).set_delay(0.12)
	if _centered():
		# 1) dải bung ngang từ giữa ra hai bên
		_band.scale.x = 0.0
		tw.tween_property(_band, "scale:x", 1.0, 0.3)
		for l in _band_lines:
			l.scale.x = 0.0
			tw.tween_property(l, "scale:x", 1.0, 0.36).set_delay(0.04)
		# 2) chữ phụ hạ nhẹ xuống
		var sub_y := _sub.position.y
		_sub.position.y = sub_y - 24.0
		tw.tween_property(_sub, "position:y", sub_y, 0.3).set_delay(0.12)
	else:
		var dir := 1.0 if right_side else -1.0
		# 1) dải xéo quét vào từ mép màn hình
		_band.position.x = dir * (BAND_W + 200.0)
		tw.tween_property(_band, "position:x", 0.0, 0.28)
		for l in _band_lines:
			l.position.x = dir * (BAND_W + 400.0)
			tw.tween_property(l, "position:x", 0.0, 0.34).set_delay(0.04)
		# 2) chữ phụ trượt nhẹ vào
		var sub_x := _sub.position.x
		_sub.position.x = sub_x + dir * 60.0
		tw.tween_property(_sub, "position:x", sub_x, 0.3).set_delay(0.12)
	# 3) chữ chính đập xuống: to + trong suốt → đúng cỡ trong 0.14 s
	_title.scale = Vector2.ONE * 2.4
	_title.modulate.a = 0.0
	_glow.scale = _title.scale
	var slam := _tween().set_parallel(true)
	slam.tween_property(_title, "scale", Vector2.ONE, 0.14).set_delay(0.18).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_IN)
	slam.tween_property(_glow, "scale", Vector2.ONE, 0.14).set_delay(0.18).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_IN)
	slam.tween_property(_title, "modulate:a", 1.0, 0.1).set_delay(0.18)
	slam.chain().tween_callback(_impact)

## Khoảnh khắc chữ chạm: sáng trắng rồi về màu, sóng chữ bung ra, gạch chân chạy, tàn lửa phun.
func _impact() -> void:
	_shake = 1.0
	_title.modulate = Color(2.2, 2.0, 1.7, 1.0)        # quá sáng (HDR modulate) rồi tụt về
	var tw := _tween().set_parallel(true)
	tw.tween_property(_title, "modulate", Color.WHITE, 0.35).set_trans(Tween.TRANS_CUBIC)
	_ghost.visible = true
	_ghost.scale = Vector2.ONE
	_ghost.modulate = ghost_color
	tw.tween_property(_ghost, "scale", Vector2.ONE * 1.45, 0.45).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(_ghost, "modulate:a", 0.0, 0.45)
	_rule.size.x = 0.0
	var rw := _rule_width()
	tw.tween_property(_rule, "size:x", rw, 0.4).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	if _centered():
		_rule.position.x = _cx
		tw.tween_property(_rule, "position:x", _cx - rw * 0.5, 0.4).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	elif right_side:
		_rule.position.x = _rule_right()
		tw.tween_property(_rule, "position:x", _rule_right() - rw, 0.4).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	_embers.restart()
	_embers.emitting = true

# ------------------------------------------------------------ giao diện
func _build() -> void:
	_screen = Control.new()
	_screen.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if ResourceLoader.exists(THEME_PATH):
		_screen.theme = load(THEME_PATH)
	add_child(_screen)
	_root = Control.new()
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_screen.add_child(_root)
	_fit()

	# dải xéo: đậm ở phía góc (hoặc giữa), nhạt dần ra ngoài
	_band = Polygon2D.new()
	_root.add_child(_band)
	# gạch viền trên/dưới dải
	for i in 2:
		var l := Line2D.new()
		l.width = (4.0 if i == 0 else 2.0) * maxf(_k(), 0.6)
		l.default_color = edge_color
		l.gradient = Gradient.new()
		_root.add_child(l)
		_band_lines.append(l)

	_glow = _make_label(Color(0, 0, 0, 0), glow_color, roundi(38 * _k()))
	_ghost = _make_label(Color(ghost_color, 1.0), Color(edge_color, 0.6), roundi(12 * _k()))
	_ghost.visible = false
	_title = _make_label(fill_color, ink_color, roundi(12 * _k()))
	_title.add_theme_color_override("font_shadow_color", shadow_color)
	_title.add_theme_constant_override("shadow_offset_x", 0)
	_title.add_theme_constant_override("shadow_offset_y", roundi(7 * _k()))
	_title.add_theme_constant_override("shadow_outline_size", roundi(14 * _k()))

	_sub = Label.new()
	_sub.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_sub.text = subtitle.to_upper()
	_sub.visible = subtitle != ""
	var sf := FontVariation.new()
	sf.base_font = _FONT_SUB
	sf.spacing_glyph = 9
	_sub.add_theme_font_override("font", sf)
	_sub.add_theme_font_size_override("font_size", roundi(34 * maxf(_k(), 0.75)))
	_sub.add_theme_color_override("font_color", sub_color)
	_sub.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	_sub.add_theme_constant_override("outline_size", 8)
	_root.add_child(_sub)

	_rule = ColorRect.new()
	_rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rule.color = edge_color
	_rule.size = Vector2(0, maxf(5.0 * _k(), 3.0))
	_root.add_child(_rule)

	_embers = CPUParticles2D.new()
	_embers.emitting = false
	_embers.amount = 60
	_embers.lifetime = 1.4
	_embers.explosiveness = 0.35
	_embers.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	_embers.direction = Vector2(0, -1)
	_embers.spread = 35.0
	_embers.gravity = Vector2(0, -60)
	_embers.initial_velocity_min = 60.0
	_embers.initial_velocity_max = 220.0
	_embers.scale_amount_min = 3.0
	_embers.scale_amount_max = 7.0
	var ramp := Gradient.new()
	ramp.set_color(0, ember_from)
	ramp.set_color(1, ember_to)
	_embers.color_ramp = ramp
	_embers.use_fixed_seed = false
	_root.add_child(_embers)
	_root.move_child(_embers, 1)                 # sau dải, trước chữ

	_layout()

func _make_label(font_col: Color, outline_col: Color, outline: int) -> Label:
	var l := Label.new()
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.text = title.to_upper()
	l.add_theme_font_override("font", _FONT_TITLE)
	l.add_theme_font_size_override("font_size", title_size)
	l.add_theme_color_override("font_color", font_col)
	l.add_theme_color_override("font_outline_color", outline_col)
	l.add_theme_constant_override("outline_size", outline)
	if _centered():
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	else:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT if right_side else HORIZONTAL_ALIGNMENT_LEFT
	_root.add_child(l)
	return l

## Đặt vị trí theo khung màn hình hiện tại.
func _layout() -> void:
	if _title == null:
		return
	if _centered():
		_layout_center()
	else:
		_layout_corner()

func _place_title(pos: Vector2, tsize: Vector2) -> void:
	_title_base = pos
	for l in [_title, _glow, _ghost]:
		(l as Label).size = tsize
		(l as Label).position = _title_base
		(l as Label).pivot_offset = tsize * 0.5
	_embers.position = _title_base + tsize * 0.5
	_embers.emission_rect_extents = Vector2(tsize.x * 0.5, tsize.y * 0.25)

func _set_line(l: Line2D, a: Vector2, b: Vector2, mid_strong: bool) -> void:
	l.points = PackedVector2Array([a, b])
	var g := Gradient.new()
	if mid_strong:
		g.offsets = PackedFloat32Array([0.0, 0.5, 1.0])
		g.colors = PackedColorArray([Color(edge_color, 0.0), Color(edge_color, 1.0), Color(edge_color, 0.0)])
	else:
		g.set_color(0, Color(edge_color, 1.0))
		g.set_color(1, Color(edge_color, 0.0))
	l.gradient = g

## Góc dưới trái / phải (Viêm đế).
func _layout_corner() -> void:
	var k := _k()
	var w := _screen.size.x
	var bh := _band_h()
	var bottom := _screen.size.y - BOTTOM
	var top := bottom - bh
	var tsize := _title.get_minimum_size()
	var x0 := MARGIN_X if not right_side else w - MARGIN_X - tsize.x
	# chữ chính nằm giữa dải theo chiều dọc, lệch xuống một chút
	_place_title(Vector2(x0, top + bh * 0.5 - tsize.y * 0.5 + 18.0 * k), tsize)
	var ssize := _sub.get_minimum_size()
	_sub.position = Vector2(x0 + 8.0 if not right_side else w - MARGIN_X - ssize.x - 8.0, top + 6.0)
	_rule.position = Vector2(MARGIN_X if not right_side else _rule_right(), _title_base.y + tsize.y - 26.0 * k)
	# dải xéo (toạ độ theo góc, đối xứng khi ở bên phải)
	var s := -1.0 if right_side else 1.0
	var edge := 0.0 if not right_side else w
	_band.position = Vector2.ZERO
	_band.scale = Vector2.ONE
	_band.polygons = []
	_band.polygon = PackedVector2Array([
		Vector2(edge, top), Vector2(edge + s * (BAND_W + SLANT), top),
		Vector2(edge + s * BAND_W, bottom), Vector2(edge, bottom)])
	_band.vertex_colors = PackedColorArray([band_dark, band_fade, band_fade, band_dark])
	_set_line(_band_lines[0], Vector2(edge, top), Vector2(edge + s * (BAND_W + SLANT), top), false)
	_set_line(_band_lines[1], Vector2(edge, bottom), Vector2(edge + s * BAND_W, bottom), false)
	for l in _band_lines:
		l.position = Vector2.ZERO
		l.scale = Vector2.ONE

## Dải ngang giữa phía trên màn hình: đậm ở giữa, nhạt ra hai bên, hai đầu xéo.
func _layout_center() -> void:
	var k := _k()
	_cx = _screen.size.x * 0.5
	var bh := _band_h()
	var top := TOP
	var tsize := _title.get_minimum_size()
	_place_title(Vector2(_cx - tsize.x * 0.5, top + bh * 0.5 - tsize.y * 0.5 + 18.0 * k), tsize)
	var ssize := _sub.get_minimum_size()
	_sub.position = Vector2(_cx - ssize.x * 0.5, top + 4.0)
	_rule.position = Vector2(_cx - _rule_width() * 0.5, _title_base.y + tsize.y - 26.0 * k)
	# dải: toạ độ quanh tâm dải để bung scale.x từ giữa
	var hw := maxf(tsize.x * 0.5 + 300.0 * k, 600.0 * k)
	var h := bh * 0.5
	var sl := SLANT * k * 0.5
	var center := Vector2(_cx, top + h)
	_band.position = center
	_band.polygon = PackedVector2Array([
		Vector2(-hw + sl, -h), Vector2(0, -h), Vector2(hw + sl, -h),
		Vector2(hw - sl, h), Vector2(0, h), Vector2(-hw - sl, h)])
	_band.polygons = [PackedInt32Array([0, 1, 4, 5]), PackedInt32Array([1, 2, 3, 4])]
	_band.vertex_colors = PackedColorArray([band_fade, band_dark, band_fade, band_fade, band_dark, band_fade])
	_set_line(_band_lines[0], Vector2(-hw + sl, -h), Vector2(hw + sl, -h), true)
	_set_line(_band_lines[1], Vector2(-hw - sl, h), Vector2(hw - sl, h), true)
	for l in _band_lines:
		l.position = center

func _rule_width() -> float:
	return _title.get_minimum_size().x + 120.0 * _k()

func _rule_right() -> float:
	return _screen.size.x - MARGIN_X

## Khung thiết kế 1920×1080 thu về đúng cửa sổ, giống các UI khác (TWFUI).
func _fit() -> void:
	if _screen:
		TWFUI.fit_control(_screen, TWFUI.screen_size(self))
		_layout()
