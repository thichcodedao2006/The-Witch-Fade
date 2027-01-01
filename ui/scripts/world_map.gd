class_name TWFWorldMap
extends Control
const _FONT_PLACE := preload("res://ui/theme/font_title_cormorant_sc_heavy.tres")

## Bản đồ lớn: M để mở / đóng (Esc cũng đóng). Lấy ảnh bản đồ, người chơi và các dấu từ minimap.
## Lăn chuột: phóng to quanh con trỏ · Kéo chuột: di chuyển bản đồ.

const PLAYER_ICON := preload("res://assets/ui/Man_01_HUD/02_Minimap/MM_Player.png")

@export var pause_game := true
## Lề quanh khung bản đồ (px trong khung thiết kế 1920×1080).
@export var margin := 90.0
@export var max_zoom := 4.0
@export var zoom_step := 1.15
## Độ to icon trên bản đồ lớn (không đổi khi phóng to).
@export var icon_scale := 1.5

@export_group("Chú thích")
## Bảng chú thích dấu nhiệm vụ ở góc dưới-trái bản đồ.
@export var show_legend := true
## Lấy thẳng từ QuestTarget để luôn trùng màu chấm đỏ.
@export var legend_quest_color := QuestTarget.MARKER_COLOR
@export var legend_font_size := 23
@export var legend_icon_size := 36.0

## Minimap nguồn — HUD gán.
var source: TWFMinimap
## Có được mở lúc này không — HudBinder gán (không mở khi đang thoại / cutscene).
var can_open: Callable

var _view: Control
var _layer: Control
var _map: TextureRect
var _markers_root: Control
## Lớp vẽ vòng sóng quanh dấu nhiệm vụ (dưới icon).
var _rings: Control
var _has_rings := false
## Dòng chú thích dấu cửa hàng, chỉ hiện khi bản đồ có cửa hàng.
var _shop_legend: Control
var _player_icon: TextureRect
var _title: Label
var _fit := 1.0
var _zoom := 1.0
var _scale := 1.0
var _pos := Vector2.ZERO
var _dragging := false

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	mouse_filter = Control.MOUSE_FILTER_STOP
	_build()
	DialogManager.dialog_started.connect(func(_t: String) -> void: close())

func _build() -> void:
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.75)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dim)

	_view = Control.new()
	_view.clip_contents = true
	_view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_view.set_anchors_preset(Control.PRESET_FULL_RECT)
	_view.offset_left = margin
	_view.offset_top = margin
	_view.offset_right = -margin
	_view.offset_bottom = -margin
	add_child(_view)

	_layer = Control.new()
	_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_view.add_child(_layer)
	_map = TextureRect.new()
	_map.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_layer.add_child(_map)
	_rings = Control.new()
	_rings.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rings.draw.connect(_draw_rings)
	_layer.add_child(_rings)
	_markers_root = Control.new()
	_markers_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_layer.add_child(_markers_root)
	_player_icon = TextureRect.new()
	_player_icon.texture = PLAYER_ICON
	_player_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_layer.add_child(_player_icon)

	_title = Label.new()
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title.set_anchors_preset(Control.PRESET_TOP_WIDE)
	_title.offset_top = 20.0
	_title.offset_bottom = 80.0
	_title.add_theme_font_size_override("font_size", 38)
	_title.add_theme_font_override("font", _FONT_PLACE)
	_title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_title)

	var hint := Label.new()
	hint.text = _hint_text()
	TWFSettings.add_keybind_listener(func():
		if is_instance_valid(hint):
			hint.text = _hint_text())
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	hint.offset_top = -70.0
	hint.offset_bottom = -20.0
	hint.add_theme_font_size_override("font_size", 25)
	hint.modulate = Color(1, 1, 1, 0.8)
	hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(hint)

	if show_legend:
		_build_legend()

# =================== Mở / đóng ===================

func _hint_text() -> String:
	if TWFTouch.is_active():
		return "Kéo để di chuyển bản đồ"
	return "%s / Esc: Đóng   ·   Lăn chuột: Phóng to   ·   Kéo chuột: Di chuyển" \
		% TWFSkillSlot.key_or(&"open_map", "M", "")

func toggle() -> void:
	if visible:
		close()
	else:
		open()

func open() -> void:
	if visible or source == null or source.map_texture == null:
		return
	if DialogManager.is_running() or CutsceneDirector.is_playing():
		return
	if can_open.is_valid() and not can_open.call():
		return
	_map.texture = source.map_texture
	_map.size = source.map_texture.get_size()
	var area := source.get_area_name()
	_title.text = area if area != "" else "Bản đồ"     # ngoài mọi khu vực: tiêu đề chung
	_rebuild_markers()
	visible = true
	if pause_game and GameManager.state == Constants.GameState.PLAYING:
		GameManager.set_state(Constants.GameState.MENU)
	_fit_to_view()

func close() -> void:
	if not visible:
		return
	visible = false
	_dragging = false
	if pause_game and GameManager.state == Constants.GameState.MENU:
		GameManager.set_state(Constants.GameState.PLAYING)

# =================== Vẽ ===================

func _view_size() -> Vector2:
	return size - Vector2(margin, margin) * 2.0

func _to_map(w: Vector2) -> Vector2:
	var r := source.world_rect
	return (w - r.position) / r.size * source.map_texture.get_size()

func _rebuild_markers() -> void:
	for c in _markers_root.get_children():
		c.queue_free()
	_has_rings = false
	var has_shop := false
	for d in source.get_markers():
		has_shop = has_shop or d["texture"] == TWFMinimap.get_icon(ShopMapMarker.MARKER_KIND)
		var m := TextureRect.new()
		m.texture = d["texture"]
		m.modulate = d["color"]
		m.mouse_filter = Control.MOUSE_FILTER_IGNORE
		m.size = m.texture.get_size()
		m.pivot_offset = m.size * 0.5
		m.set_meta("p", _to_map(d["pos"]))
		m.set_meta("ring", d.get("ring", false))
		_has_rings = _has_rings or d.get("ring", false)
		_markers_root.add_child(m)
	if _shop_legend:                            # null khi tắt show_legend
		_shop_legend.visible = has_shop
	for d in source.get_place_labels():
		var l := Label.new()
		l.text = d["text"]
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		l.theme_type_variation = &"HudTitle"
		l.add_theme_font_size_override("font_size", source.place_font_size)
		l.add_theme_color_override("font_color", source.place_color)
		l.add_theme_constant_override("outline_size", 5)
		l.set_meta("p", _to_map(d["pos"]))
		_markers_root.add_child(l)
		_markers_root.move_child(l, 0)          # dưới các icon
		l.reset_size()                          # đo lại khi đã vào cây (đã có font theme)
		l.pivot_offset = l.size * 0.5
	_player_icon.size = PLAYER_ICON.get_size()
	_player_icon.pivot_offset = _player_icon.size * 0.5
	_player_icon.rotation = source.get_player_rotation()
	_player_icon.set_meta("p", _to_map(source.get_player_position()))

func _fit_to_view() -> void:
	var vs := _view_size()
	var ts := _map.size
	_fit = minf(vs.x / ts.x, vs.y / ts.y)
	_zoom = 1.0
	_apply(_fit, (vs - ts * _fit) * 0.5)

## Đặt tỉ lệ + vị trí lớp bản đồ; kẹp để không kéo bản đồ ra khỏi khung.
func _apply(s: float, pos: Vector2) -> void:
	var vs := _view_size()
	var ms := _map.size * s
	pos.x = (vs.x - ms.x) * 0.5 if ms.x <= vs.x else clampf(pos.x, vs.x - ms.x, 0.0)
	pos.y = (vs.y - ms.y) * 0.5 if ms.y <= vs.y else clampf(pos.y, vs.y - ms.y, 0.0)
	_scale = s
	_pos = pos
	_layer.scale = Vector2(s, s)
	_layer.position = pos
	var icon := Vector2.ONE * icon_scale / s
	for m in _markers_root.get_children():
		m.scale = icon
		m.position = m.get_meta("p") - m.size * 0.5
	_player_icon.scale = icon
	_player_icon.position = _player_icon.get_meta("p") - _player_icon.size * 0.5

func _zoom_at(local_pos: Vector2, factor: float) -> void:
	var z := clampf(_zoom * factor, 1.0, max_zoom)
	if is_equal_approx(z, _zoom):
		return
	var in_view := local_pos - _view.position
	var map_pt := (in_view - _pos) / _scale
	_zoom = z
	var s := _fit * _zoom
	_apply(s, in_view - map_pt * s)

## Phóng to / thu nhỏ quanh giữa khung (nút + và − của bản cảm ứng).
func zoom_by(factor: float) -> void:
	_zoom_at(size * 0.5, factor)

func _process(_d: float) -> void:
	if visible and _has_rings:
		_rings.queue_redraw()

## Vòng sóng như minimap (thông số lấy từ minimap nguồn). Cỡ vòng nhân icon_scale cho khớp icon.
func _draw_rings() -> void:
	if source == null:
		return
	for m in _markers_root.get_children():
		if m.is_queued_for_deletion() or not m.get_meta("ring", false):
			continue
		source.draw_rings_at(_rings, m.get_meta("p"), source.ring_color * m.modulate, icon_scale / _scale)

# =================== Nhập liệu ===================

func _unhandled_input(e: InputEvent) -> void:
	if e.is_action_pressed(&"open_map") and not e.is_echo():   # đổi được trong Cài đặt → Điều khiển
		if not visible and (DialogManager.is_running() or CutsceneDirector.is_playing()):
			return                     # đang thoại / cutscene: bỏ qua phím M
		toggle()
		get_viewport().set_input_as_handled()
		return
	if not visible:
		return
	if e.is_action_pressed("ui_cancel"):
		close()
	get_viewport().set_input_as_handled()      # đang mở bản đồ: nuốt mọi phím

func _gui_input(e: InputEvent) -> void:
	var mb := e as InputEventMouseButton
	if mb:
		if mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_UP:
			_zoom_at(mb.position, zoom_step)
		elif mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_zoom_at(mb.position, 1.0 / zoom_step)
		elif mb.button_index == MOUSE_BUTTON_LEFT:
			_dragging = mb.pressed
	var mm := e as InputEventMouseMotion
	if mm and _dragging:
		_apply(_scale, _pos + mm.relative)
	accept_event()

# =================== Chú thích ===================

func _build_legend() -> void:
	var panel := PanelContainer.new()
	panel.name = "Legend"
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	panel.grow_vertical = Control.GROW_DIRECTION_BEGIN      # cao thêm thì mọc lên trên
	panel.offset_left = margin + 20.0
	panel.offset_bottom = -margin - 20.0
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.08, 0.06, 0.04, 0.8)
	sb.set_corner_radius_all(12)
	sb.set_content_margin_all(16)
	panel.add_theme_stylebox_override("panel", sb)
	add_child(panel)

	var rows := VBoxContainer.new()
	rows.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rows.add_theme_constant_override("separation", 8)
	panel.add_child(rows)

	rows.add_child(_legend_row([_legend_icon(TWFMinimap.get_icon(QuestTarget.MARKER_KIND), legend_quest_color)],
		"Nhiệm vụ chính đang theo dõi"))
	rows.add_child(_legend_row([_legend_icon(TWFMinimap.get_icon(QuestTarget.MARKER_KIND), QuestTarget.SIDE_MARKER_COLOR)],
		"Nhiệm vụ phụ đang theo dõi"))
	_shop_legend = _legend_row([_legend_icon(TWFMinimap.get_icon(ShopMapMarker.MARKER_KIND), Color.WHITE)], "Tiệm trang bị")
	rows.add_child(_shop_legend)

func _legend_row(icons: Array, text: String) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 6)
	for ic in icons:
		row.add_child(ic)
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(8, 0)
	row.add_child(gap)
	row.add_child(_legend_label(text))
	return row

func _legend_icon(tex: Texture2D, tint: Color) -> TextureRect:
	var t := TextureRect.new()
	t.texture = tex
	t.modulate = tint
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	t.custom_minimum_size = Vector2(legend_icon_size, legend_icon_size)
	return t

func _legend_swatch(c: Color) -> Control:
	var holder := CenterContainer.new()
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var r := ColorRect.new()
	r.color = c
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.custom_minimum_size = Vector2(18, 18)
	holder.add_child(r)
	return holder

func _legend_label(text: String) -> Label:
	var l := Label.new()
	l.text = text
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", legend_font_size)
	return l
