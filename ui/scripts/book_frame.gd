## Khung "Sổ phù thủy" dùng chung cho các trang (Túi đồ, Kỹ năng, Nhiệm vụ…):
## bìa da mở có chiều sâu + 2 trang giấy, panel tiêu đề phía trên,
## bookmark ruy-băng phân màu dọc cạnh phải, và dòng gợi ý phím ở chân sách.
extends Control
class_name TWFBookFrame
const _FONT_BOLD := preload("res://ui/theme/font_body_fira_700.tres")

signal tab_pressed(tab_name: String)

## Vùng trang giấy (parchment) trong khung thiết kế 1920×1080 — dùng cho hiệu ứng lật trang & uốn cong trang.
const PAGE_RECT := Rect2(228.0, 148.0, 1336.0, 748.0)
const WARP_SHADER := preload("res://ui/shaders/book_page_warp.gdshader")

const BOOKMARK_DIR := "res://assets/ui/Man_00_SoPhuThuy_Chung/"
const TAB_STYLES := {
	"Túi đồ": "Amber",
	"Kỹ năng": "Blue",
	"Nhiệm vụ": "Green",
	"Bản đồ": "Purple",
	"Tài liệu": "Red",
	"Âm thanh": "Purple",
	"Điều khiển": "Amber",
}

## Tên tab đang mở (trùng metadata tab_name trên nút bookmark).
@export var active_tab := "Nhiệm vụ":
	set(v):
		active_tab = v
		if is_node_ready(): _refresh_tabs()
@export var show_ribbon := false:
	set(v):
		show_ribbon = v
		if is_node_ready(): $Ribbon.visible = v
## Gợi ý chân trang, mỗi dòng "Phím|Việc làm", vd "Tab|Đóng". Tối đa 6.
@export var hints: PackedStringArray = ["Tab|Đóng", "Q / E|Lật trang"]:
	set(v):
		hints = v
		if is_node_ready(): _refresh_hints()
## Các tab chưa có nội dung (bấm không có tác dụng).
@export var disabled_tabs: PackedStringArray = ["Bản đồ", "Tài liệu"]

## Bật hiệu ứng uốn cong nội dung bám theo mặt giấy cong + bóng gáy sách.
@export var enable_page_warp := true

@onready var _tabs: VBoxContainer = $Tabs
@onready var _hints: HBoxContainer = $Footer

var _tex_cache: Dictionary = {}
var _tab_tweens: Dictionary = {}
var _tab_badge_tweens: Dictionary = {}
var _warp_container: SubViewportContainer
var _warp_vp: SubViewport
var _warp_mat: ShaderMaterial

func _ready() -> void:
	$Ribbon.visible = show_ribbon
	for b in _tabs.get_children():
		var btn := b as Button
		if btn == null:
			continue
		var tname := _tab_name(btn)
		btn.disabled = tname in disabled_tabs
		btn.pressed.connect(_on_tab.bind(btn))
		btn.mouse_entered.connect(_on_tab_hover.bind(btn, true))
		btn.mouse_exited.connect(_on_tab_hover.bind(btn, false))
	_refresh_tabs(true)
	_refresh_hints()
	if not Engine.is_editor_hint():
		TWFSettings.add_keybind_listener(_refresh_hints)     # đổi giữa phím chuột và cảm ứng
	if enable_page_warp and not Engine.is_editor_hint():
		_attach_page_warp.call_deferred()
	set_process(not Engine.is_editor_hint())

func _process(_dt: float) -> void:
	if not is_visible_in_tree():
		return
	var vig := $Vignette as Control
	if get_viewport() != get_tree().root:
		# Đang bị chụp trong SubViewport lật trang → giữ Vignette về khung gốc 1920×1080
		vig.position = Vector2.ZERO
		vig.size = TWFUI.SCREEN
		return
	_cover_screen(vig)

## Kéo một Control ra phủ kín vùng nhìn thấy của viewport, bất kể trang đang scale/căn giữa thế nào.
func _cover_screen(c: Control) -> void:
	var inv := c.get_parent().get_global_transform_with_canvas().affine_inverse() as Transform2D
	var vr := get_viewport().get_visible_rect()
	var tl: Vector2 = inv * vr.position
	var br: Vector2 = inv * vr.end
	c.position = tl
	c.size = br - tl

## Bọc 2 vùng nội dung Left và Right/Detail của trang cha vào SubViewportContainer + SubViewport
## có shader uốn cong mặt giấy (giữ nguyên clip_children, tương tác chuột, kéo thả, và mọi @onready path).
func _attach_page_warp() -> void:
	var page := get_parent() as Control
	if page == null or _warp_container != null:
		return
	var targets: Array[Control] = []
	for node_name in ["Left", "Right", "Detail"]:
		var n := page.get_node_or_null(node_name) as Control
		if n != null:
			targets.append(n)
	if targets.is_empty():
		return

	_warp_mat = ShaderMaterial.new()
	_warp_mat.shader = WARP_SHADER

	_warp_container = SubViewportContainer.new()
	_warp_container.name = "CurvedPages"
	_warp_container.position = PAGE_RECT.position
	_warp_container.size = PAGE_RECT.size
	_warp_container.stretch = false
	_warp_container.mouse_filter = Control.MOUSE_FILTER_PASS
	_warp_container.material = _warp_mat
	page.add_child(_warp_container)
	page.move_child(_warp_container, get_index() + 1)

	_warp_vp = SubViewport.new()
	_warp_vp.name = "PageWarpViewport"
	_warp_vp.size = Vector2i(int(PAGE_RECT.size.x), int(PAGE_RECT.size.y))
	_warp_vp.transparent_bg = true
	_warp_vp.disable_3d = true
	_warp_vp.handle_input_locally = false
	_warp_vp.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	_warp_vp.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_LINEAR
	_warp_container.add_child(_warp_vp)

	var root_offset := Control.new()
	root_offset.name = "Offset"
	root_offset.position = -PAGE_RECT.position
	root_offset.size = TWFUI.SCREEN
	root_offset.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var inherited_theme := _find_theme(page)
	if inherited_theme != null:
		root_offset.theme = inherited_theme
	_warp_vp.add_child(root_offset)

	for n in targets:
		n.reparent(root_offset, false)

func _find_theme(from: Control) -> Theme:
	var cur: Node = from
	while cur != null:
		if cur is Control and (cur as Control).theme != null:
			return (cur as Control).theme
		cur = cur.get_parent()
	return null

## Đổi tọa độ và bề rộng của một Control con (dù nằm trong SubViewport cong hay trực tiếp trên trang)
## sang hệ tọa độ 1920×1080 cục bộ của trang cha — dùng để đặt Tooltip chuẩn xác.
func control_to_page_local(c: Control, page: Control) -> Vector2:
	if _warp_vp != null and c.get_viewport() == _warp_vp:
		return c.global_position + PAGE_RECT.position
	return (c.global_position - page.global_position) / page.scale

func control_width_in_page(c: Control, page: Control) -> float:
	if _warp_vp != null and c.get_viewport() == _warp_vp:
		return c.get_global_rect().size.x
	return c.get_global_rect().size.x / maxf(page.scale.x, 0.001)

func _tab_name(btn: Button) -> String:
	return String(btn.get_meta("tab_name", btn.text))

func _get_tex(path: String) -> Texture2D:
	if not _tex_cache.has(path):
		_tex_cache[path] = load(path)
	return _tex_cache[path]

func _on_tab(btn: Button) -> void:
	var tname := _tab_name(btn)
	btn.set_pressed_no_signal(tname == active_tab)
	if tname != active_tab:
		tab_pressed.emit(tname)

func _on_tab_hover(btn: Button, hovered: bool) -> void:
	if btn.disabled:
		return
	var is_active := _tab_name(btn) == active_tab
	_animate_tab(btn, 14.0 if is_active else (7.0 if hovered else 0.0), false)

func _animate_tab(btn: Button, target_x: float, immediate: bool) -> void:
	var visual := btn.get_node_or_null("Visual") as Control
	if visual == null:
		return
	if _tab_tweens.has(btn) and is_instance_valid(_tab_tweens[btn]):
		(_tab_tweens[btn] as Tween).kill()
	if immediate or not is_inside_tree():
		visual.position.x = target_x
		return
	var tw := create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tw.tween_property(visual, "position:x", target_x, 0.14)
	_tab_tweens[btn] = tw

func tab_names() -> PackedStringArray:
	var out: PackedStringArray = []
	for b in _tabs.get_children():
		var btn := b as Button
		if btn and not btn.disabled:
			out.append(_tab_name(btn))
	return out

func _refresh_tabs(immediate := false) -> void:
	for b in _tabs.get_children():
		var btn := b as Button
		if btn == null:
			continue
		var tname := _tab_name(btn)
		var is_active := tname == active_tab
		btn.set_pressed_no_signal(is_active)
		var color_key: String = TAB_STYLES.get(tname, "Amber")
		var suffix := "_Active" if is_active else ""
		var bg := btn.get_node_or_null("Visual/Ribbon") as TextureRect
		if bg:
			bg.texture = _get_tex(BOOKMARK_DIR + "BK_Bookmark_%s%s.png" % [color_key, suffix])
		var lbl := btn.get_node_or_null("Visual/Content/Label") as Label
		if lbl:
			lbl.add_theme_color_override("font_color", Color("#FFF8E1") if is_active else Color("#EDE2CC"))
		btn.modulate = Color(0.82, 0.78, 0.75, 0.52) if btn.disabled else Color.WHITE
		btn.z_index = 2 if is_active else 0
		_animate_tab(btn, 14.0 if is_active else 0.0, immediate)

func _refresh_hints() -> void:
	_hints.visible = not TWFTouch.is_active()     # cảm ứng không có phím để gợi ý
	var slots := _hints.get_children()
	for i in slots.size():
		var slot := slots[i] as Control
		if i >= hints.size():
			slot.visible = false
			continue
		var parts := hints[i].split("|")
		slot.visible = true
		(slot.get_node("Key/Label") as Label).text = parts[0]
		(slot.get_node("Text") as Label).text = parts[1] if parts.size() > 1 else ""

## Bật / tắt badge NEW nhấp nháy trên một thẻ bookmark cụ thể (vd "Túi đồ").
func set_tab_new(tab_name: String, on: bool) -> void:
	if not is_node_ready():
		return
	for b in _tabs.get_children():
		var btn := b as Button
		if btn == null or _tab_name(btn) != tab_name:
			continue
		var visual := btn.get_node_or_null("Visual") as Control
		if visual == null:
			continue
		var badge := visual.get_node_or_null("NewBadge") as Control
		if badge == null:
			if not on:
				return
			badge = _create_tab_new_badge()
			visual.add_child(badge)
		if _tab_badge_tweens.has(tab_name) and is_instance_valid(_tab_badge_tweens[tab_name]):
			(_tab_badge_tweens[tab_name] as Tween).kill()
			_tab_badge_tweens.erase(tab_name)
		badge.visible = on
		badge.modulate.a = 1.0
		badge.scale = Vector2.ONE
		if on and is_inside_tree():
			badge.pivot_offset = badge.size * 0.5
			var tw := create_tween().set_loops()
			tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
			tw.tween_property(badge, "modulate:a", 0.45, 0.55).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
			tw.parallel().tween_property(badge, "scale", Vector2(1.08, 1.08), 0.55).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
			tw.tween_property(badge, "modulate:a", 1.0, 0.55).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
			tw.parallel().tween_property(badge, "scale", Vector2.ONE, 0.55).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
			_tab_badge_tweens[tab_name] = tw
		return

func _create_tab_new_badge() -> Label:
	var lbl := Label.new()
	lbl.name = "NewBadge"
	lbl.position = Vector2(74.0, -2.0)
	lbl.size = Vector2(64.0, 24.0)
	lbl.text = "NEW!"
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lbl.add_theme_color_override("font_color", Color(1.0, 0.93, 0.12, 1.0))
	lbl.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.85))
	lbl.add_theme_color_override("font_outline_color", Color(0.05, 0.03, 0.02, 1.0))
	lbl.add_theme_constant_override("shadow_offset_x", 1)
	lbl.add_theme_constant_override("shadow_offset_y", 2)
	lbl.add_theme_constant_override("outline_size", 5)
	lbl.add_theme_font_size_override("font_size", 14)
	lbl.add_theme_font_override("font", _FONT_BOLD)
	return lbl
