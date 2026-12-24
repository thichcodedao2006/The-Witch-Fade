## Minimap tròn: ảnh bản đồ cuộn theo người chơi (người chơi luôn ở tâm), có dấu mục tiêu / NPC / điểm nghỉ / quái.
## Bản thiết kế mới bỏ nút +/−; vẫn giữ set_zoom() để code gọi (vd. con lăn chuột).
extends Control
class_name TWFMinimap

const ICONS := {
	"objective": preload("res://assets/ui/Man_01_HUD/02_Minimap/MM_Icon_Objective.png"),
	"quest_npc": preload("res://assets/ui/Man_01_HUD/02_Minimap/MM_Icon_QuestNPC.png"),
	"checkpoint": preload("res://assets/ui/Man_01_HUD/02_Minimap/MM_Icon_Checkpoint.png"),
	"enemy": preload("res://assets/ui/Man_01_HUD/02_Minimap/MM_Icon_Enemy.png"),
	"new_quest": preload("res://assets/ui/Man_01_HUD/02_Minimap/MM_Icon_Objective.png"),
	"goal": preload("res://assets/ui/Man_01_HUD/02_Minimap/MM_Icon_QuestNPC.png"),
}

## Dấu X "địa điểm cần làm" — vẽ bằng code (chưa có PNG). Nét trắng + viền tối, tô màu qua modulate.
static var _x_icon: Texture2D
## Chấm tròn dấu nhiệm vụ (loại "quest") — vẽ bằng code, tô đỏ qua modulate, vòng sóng tỏa ra quanh chấm.
static var _dot_icon: Texture2D
## Túi tiền của cửa hàng (loại "shop"), thu nhỏ từ ảnh gốc 64 px cho cân với các dấu khác.
const SHOP_ICON := preload("res://assets/ui/Man_01_HUD/02_Minimap/MM_Icon_Shop.png")
const SHOP_ICON_SIZE := 34
static var _shop_icon: Texture2D

## Icon theo loại dấu. "target" = dấu X, "quest" = chấm tròn có quầng, đều vẽ bằng code.
static func get_icon(kind: String) -> Texture2D:
	if kind == "quest":
		if _dot_icon == null:
			_dot_icon = _make_dot_icon()
		return _dot_icon
	if kind == "target":
		if _x_icon == null:
			_x_icon = _make_x_icon()
		return _x_icon
	if kind == "shop":
		if _shop_icon == null:
			var img := SHOP_ICON.get_image()
			img.resize(SHOP_ICON_SIZE, SHOP_ICON_SIZE, Image.INTERPOLATE_LANCZOS)
			_shop_icon = ImageTexture.create_from_image(img)
		return _shop_icon
	return ICONS.get(kind)

## Cỡ X ~16 px (vừa chấm tròn / hình thoi), nét ~4 px + viền tối 1,5 px theo kiểu các icon vẽ sẵn.
static func _make_x_icon(size := 40, half_w := 1.9, outline := 1.5) -> Texture2D:
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	var pad := 12.0
	var s := float(size)
	var a1 := Vector2(pad, pad)
	var b1 := Vector2(s - pad, s - pad)
	var a2 := Vector2(s - pad, pad)
	var b2 := Vector2(pad, s - pad)
	for y in size:
		for x in size:
			var p := Vector2(x + 0.5, y + 0.5)
			var d := minf(p.distance_to(Geometry2D.get_closest_point_to_segment(p, a1, b1)),
				p.distance_to(Geometry2D.get_closest_point_to_segment(p, a2, b2)))
			var fill := clampf(half_w + 0.5 - d, 0.0, 1.0)              # lõi trắng
			var edge := clampf(half_w + outline + 0.5 - d, 0.0, 1.0)    # viền tối cho dễ nhìn trên nền map
			img.set_pixel(x, y, Color(0.08, 0.04, 0.04, edge * 0.95).lerp(Color.WHITE, fill))
	return ImageTexture.create_from_image(img)
## Chấm ~14 px: lõi trắng (tô màu qua modulate) + viền tối + quầng mờ bên ngoài.
static func _make_dot_icon(size := 40, core_r := 6.5, outline := 1.5, glow_r := 13.0) -> Texture2D:
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	var c := Vector2(size, size) * 0.5
	for y in size:
		for x in size:
			var d := Vector2(x + 0.5, y + 0.5).distance_to(c)
			var fill := clampf(core_r + 0.5 - d, 0.0, 1.0)
			var edge := clampf(core_r + outline + 0.5 - d, 0.0, 1.0)
			var glow := pow(clampf(1.0 - (d - core_r) / (glow_r - core_r), 0.0, 1.0), 2.0) * 0.55
			var col := Color(1, 1, 1, glow)                                   # quầng: cùng màu chấm
			col = col.lerp(Color(0.1, 0.03, 0.03, 0.95), edge)               # viền tối
			col = col.lerp(Color.WHITE, fill)                                 # lõi
			img.set_pixel(x, y, col)
	return ImageTexture.create_from_image(img)

@export var map_texture: Texture2D: set = set_map_texture
## vùng thế giới (toạ độ X,Z theo mét) mà ảnh bản đồ phủ
@export var world_rect := Rect2(-64, -36, 128, 72)
@export var zoom := 1.0: set = set_zoom
@export var min_zoom := 0.5
@export var max_zoom := 3.0
## Dấu "ghim" ra khỏi vòng minimap thì dính ở mép, cách mép bao nhiêu px.
@export var edge_margin := 14.0

@export_group("Tên địa điểm")
## Cỡ chữ tên địa điểm đã khám phá (px trên màn hình).
@export var place_font_size := 20
@export var place_color := Color("#F3E6C4")
@export_group("")

@export_group("Vòng sóng dấu nhiệm vụ")
## Các vòng tròn quanh dấu nhiệm vụ để người chơi biết đó là điểm cần tới.
## out = tỏa ra từ dấu · in = thu về dấu.
@export_enum("out", "in") var ring_mode := "out"
## Loại dấu có vòng sóng.
@export var ring_kinds: PackedStringArray = ["quest", "target", "goal", "new_quest", "objective"]
## Bán kính nhỏ nhất / lớn nhất của vòng (px trên màn hình).
@export var ring_min_radius := 12.0
@export var ring_max_radius := 34.0
## Thời gian một vòng chạy hết (giây) và số vòng cùng lúc.
@export var ring_period := 1.6
@export var ring_count := 2
@export var ring_width := 2.5
@export var ring_alpha := 0.9
@export_group("")


@export_group("Mũi tên chỉ đường")
## Dấu nhiệm vụ (chấm đỏ) nằm ngoài vòng minimap → thay bằng mũi tên ở mép, chỉ về phía nó.
## Chỉ có trên minimap nhỏ; bản đồ lớn vẫn vẽ chấm đỏ đúng chỗ.
@export var arrows_enabled := true
## Màu mũi tên: xanh ngọc dịu để nổi trên nền đất vàng / cỏ xanh của bản đồ; viền tối bao quanh.
@export var arrow_color := Color("#5FC4D6")
@export var arrow_outline_color := Color(0.04, 0.05, 0.12, 0.95)
## Dài / rộng mũi tên (px trên màn hình) và độ dày viền.
@export var arrow_length := 20.0
@export var arrow_width := 18.0
@export var arrow_outline := 2.0
## Ghi số mét còn lại cạnh mũi tên của mục tiêu gần nhất.
@export var show_distance := true
@export var distance_font_size := 19
@export var distance_color := Color("#F1EADB")
@export_group("")

@onready var _mask: Control = $Mask
@onready var _layer: Control = $Mask/MapLayer
@onready var _map: TextureRect = $Mask/MapLayer/Map
@onready var _markers_root: Control = $Mask/MapLayer/Markers
@onready var _area_label: Label = $AreaLabel/Label
@onready var _player_icon: Control = $Player

var _player := Vector2.ZERO
var _markers := {}
## id → Label tên địa điểm (DiscoveryZone đã khám phá).
var _places := {}
## Lớp vẽ vòng sóng, nằm dưới các icon dấu.
var _rings: Control
## Lớp vẽ mũi tên chỉ đường (con của Mask, trên cùng). Toạ độ = toạ độ Mask.
var _arrows_layer: Control
## [{pos: Vector2 (toạ độ Mask), angle: float, dist: float}]
var _arrows: Array = []

func _ready() -> void:
	_rings = Control.new()
	_rings.name = "Rings"
	_rings.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_markers_root.add_child(_rings)
	_markers_root.move_child(_rings, 0)
	_rings.draw.connect(_draw_rings)
	_arrows_layer = Control.new()
	_arrows_layer.name = "QuestArrows"
	_arrows_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_arrows_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	_mask.add_child(_arrows_layer)                 # sau Vignette → vẽ trên cùng
	_arrows_layer.draw.connect(_draw_arrows)
	set_process(false)
	if map_texture: set_map_texture(map_texture)
	_update()

func _process(_delta: float) -> void:
	_rings.queue_redraw()

## Vẽ vòng sóng quanh các dấu nhiệm vụ. Toạ độ = toạ độ lớp bản đồ (đã nhân zoom),
## nên chia cho zoom để vòng có cỡ cố định trên màn hình như icon.
func _draw_rings() -> void:
	for m in _markers.values():
		if not is_instance_valid(m) or not m.visible or not m.get_meta("ring", false):
			continue
		var center: Vector2 = m.position + m.texture.get_size() * 0.5 / zoom
		draw_rings_at(_rings, center, m.modulate, 1.0 / zoom)

## Vẽ bộ vòng sóng quanh một điểm. unit = số đơn vị toạ độ của `ci` ứng với 1 px màn hình.
## Dùng chung cho minimap và bản đồ lớn (TWFWorldMap).
func draw_rings_at(ci: CanvasItem, center: Vector2, col: Color, unit: float) -> void:
	var t := Time.get_ticks_msec() / 1000.0
	var period := maxf(ring_period, 0.1)
	var n := maxi(ring_count, 1)
	for i in n:
		var p := fposmod(t / period + float(i) / n, 1.0)     # 0 → 1
		var r: float
		var a: float
		if ring_mode == "in":
			r = lerpf(ring_max_radius, ring_min_radius, ease(p, 0.6))
			a = smoothstep(0.0, 0.35, p) * (1.0 - smoothstep(0.8, 1.0, p))
		else:
			r = lerpf(ring_min_radius, ring_max_radius, ease(p, 0.5))
			a = pow(1.0 - p, 1.5)
		ci.draw_arc(center, r * unit, 0.0, TAU, 40, Color(col, ring_alpha * a), ring_width * unit, true)

func set_map_texture(t: Texture2D) -> void:
	map_texture = t
	if is_node_ready():
		_map.texture = t
		_map.visible = t != null
		if t: _map.size = t.get_size()
		_update()

func set_zoom(z: float) -> void:
	zoom = clamp(z, min_zoom, max_zoom)
	if is_node_ready(): _update()

func set_area_name(n: String) -> void:
	_area_label.text = n
	_fit_area_label()

## Tên khu vực dài thì thu nhỏ cỡ chữ cho vừa bảng gỗ (không tràn khung).
func _fit_area_label() -> void:
	_area_label.remove_theme_font_size_override("font_size")
	var font := _area_label.get_theme_font("font")
	var base := _area_label.get_theme_font_size("font_size")
	var room := _area_label.size.x - 10.0
	var sz := base
	while sz > 14 and font.get_string_size(_area_label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, sz).x > room:
		sz -= 1
	if sz != base:
		_area_label.add_theme_font_size_override("font_size", sz)

## vị trí người chơi trên mặt đất (x, z)
func set_player_position(world_xz: Vector2) -> void:
	_player = world_xz
	_update()

## hướng mặt người chơi trên mặt đất (x, z). Icon gốc vẽ chỉ lên trên = Bắc (-Z).
func set_player_heading(forward_xz: Vector2) -> void:
	if forward_xz.length_squared() < 0.0001:
		return
	_player_icon.pivot_offset = _player_icon.size * 0.5      # xoay quanh tâm icon
	var target := atan2(forward_xz.x, -forward_xz.y)          # Bắc=0, Đông=90°, Nam=180°
	# xoay mượt thay vì giật 45° mỗi lần đổi hướng (hàm này được gọi mỗi frame)
	_player_icon.rotation = lerp_angle(_player_icon.rotation, target, 0.3)

## id: khoá tuỳ ý; kind: quest (chấm đỏ nhiệm vụ) | objective | quest_npc | checkpoint | enemy | new_quest | goal | target | shop
## pinned: ra ngoài vòng thì dính ở mép (chỉ hướng cần đi).
func set_marker(id: String, kind: String, world_xz: Vector2, pinned := false, tint := Color.WHITE) -> void:
	var tex := get_icon(kind)
	if tex == null:
		push_warning("TWFMinimap: không có loại dấu '%s'" % kind)
		return
	var m: TextureRect = _markers.get(id)
	if m == null:
		m = TextureRect.new()
		m.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_markers_root.add_child(m)
		_markers[id] = m
	m.texture = tex
	m.modulate = tint
	m.set_meta("ring", kind in ring_kinds or kind == "quest")
	m.set_meta("arrow", kind == "quest")
	_update_ring_process()
	m.set_meta("w", world_xz)
	m.set_meta("pin", pinned)
	_update()

func remove_marker(id: String) -> void:
	if _markers.has(id):
		_markers[id].queue_free()
		_markers.erase(id)
		_update_ring_process()
		_update()                               # bỏ mũi tên của dấu vừa gỡ

## Chỉ vẽ lại mỗi frame khi đang có dấu cần vòng sóng.
func _update_ring_process() -> void:
	var any := false
	for m in _markers.values():
		if m.get_meta("ring", false):
			any = true
			break
	set_process(any)
	if not any and _rings:
		_rings.queue_redraw()

## Ghi tên một địa điểm lên bản đồ tại (x, z). Nằm dưới các dấu nhiệm vụ.
func set_place_label(id: String, text: String, world_xz: Vector2) -> void:
	var l: Label = _places.get(id)
	if l == null:
		l = Label.new()
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		l.theme_type_variation = &"HudTitle"
		l.add_theme_font_size_override("font_size", place_font_size)
		l.add_theme_color_override("font_color", place_color)
		l.add_theme_constant_override("outline_size", 5)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_markers_root.add_child(l)
		_markers_root.move_child(l, 1)          # ngay trên lớp vòng sóng, dưới icon
		_places[id] = l
	if l.text != text:
		l.text = text
		l.reset_size()
	l.set_meta("w", world_xz)
	_update()

func remove_place_label(id: String) -> void:
	if _places.has(id):
		_places[id].queue_free()
		_places.erase(id)

func get_place_ids() -> Array:
	return _places.keys()

## Cho bản đồ lớn đọc lại: [{text, pos}]
func get_place_labels() -> Array:
	var out := []
	for l in _places.values():
		out.append({"text": l.text, "pos": l.get_meta("w")})
	return out

func _to_map(w: Vector2) -> Vector2:
	var t := map_texture.get_size() if map_texture else Vector2(256, 256)
	return (w - world_rect.position) / world_rect.size * t

func _update() -> void:
	if not is_node_ready(): return
	var c: Vector2 = _mask.size * 0.5
	var radius := minf(c.x, c.y) - edge_margin
	var pmap := _to_map(_player)
	_layer.scale = Vector2(zoom, zoom)
	_layer.position = c - pmap * zoom
	for l in _places.values():
		l.scale = Vector2.ONE / zoom
		l.position = _to_map(l.get_meta("w")) - l.size * 0.5 / zoom
	_arrows.clear()
	for m in _markers.values():
		m.scale = Vector2.ONE / zoom
		var p: Vector2 = _to_map(m.get_meta("w"))
		var d := (p - pmap) * zoom              # khoảng cách trên màn hình (px)
		var outside := d.length() > radius
		if arrows_enabled and outside and m.get_meta("arrow", false):
			# Ngoài vòng: ẩn chấm, vẽ mũi tên ở mép chỉ về phía nó.
			m.visible = false
			_arrows.append({"pos": c + d.normalized() * radius, "angle": d.angle(),
				"dist": (m.get_meta("w") as Vector2).distance_to(_player)})
			continue
		m.visible = true
		if m.get_meta("pin", false) and outside:
			p = pmap + d.normalized() * radius / zoom
		m.position = p - m.texture.get_size() * 0.5 / zoom
	if _arrows_layer:
		_arrows_layer.queue_redraw()

## Mũi tên tam giác ở mép vòng minimap, mũi chỉ ra ngoài về phía mục tiêu.
## Mục tiêu gần nhất có thêm số mét, đặt phía trong mũi tên (về tâm) cho khỏi bị khung che.
func _draw_arrows() -> void:
	if _arrows.is_empty():
		return
	var nearest := 0
	for i in _arrows.size():
		if _arrows[i]["dist"] < _arrows[nearest]["dist"]:
			nearest = i
	var font := get_theme_default_font()
	for i in _arrows.size():
		var a: Dictionary = _arrows[i]
		var dir := Vector2.from_angle(a["angle"])
		var side := dir.orthogonal()
		var tip: Vector2 = a["pos"]
		var base := tip - dir * arrow_length
		var pts := PackedVector2Array([tip, base + side * arrow_width * 0.5,
			base + dir * arrow_length * 0.3, base - side * arrow_width * 0.5])
		var out := PackedVector2Array()
		var center := (tip + base) * 0.5
		for q in pts:
			out.append(center + (q - center) * (1.0 + arrow_outline * 2.0 / arrow_length))
		_arrows_layer.draw_colored_polygon(out, arrow_outline_color)
		_arrows_layer.draw_colored_polygon(pts, arrow_color)
		if show_distance and i == nearest and font:
			var txt := "%d m" % roundi(a["dist"])
			var sz := font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, distance_font_size)
			var at: Vector2 = base - dir * (sz.length() * 0.5 + 6.0)
			var pos := at + Vector2(-sz.x * 0.5, sz.y * 0.3)
			_arrows_layer.draw_string_outline(font, pos, txt, HORIZONTAL_ALIGNMENT_LEFT, -1,
				distance_font_size, 4, arrow_outline_color)
			_arrows_layer.draw_string(font, pos, txt, HORIZONTAL_ALIGNMENT_LEFT, -1,
				distance_font_size, distance_color)

## Cho bản đồ lớn (TWFWorldMap) đọc lại.
func get_area_name() -> String:
	return _area_label.text

func get_player_position() -> Vector2:
	return _player

func get_player_rotation() -> float:
	return _player_icon.rotation

func get_markers() -> Array:
	var out := []
	for m in _markers.values():
		out.append({"texture": m.texture, "pos": m.get_meta("w"), "color": m.modulate,
			"ring": m.get_meta("ring", false)})
	return out
