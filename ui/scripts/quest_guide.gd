## Chỉ đường tới NPC đang chờ người chơi (trả nhiệm vụ, đưa thư…): mũi tên + chân dung tròn + số mét,
## chạy trên một vòng elip quanh giữa màn hình để không đè minimap, bảng nhiệm vụ, thanh kỹ năng.
## NPC đã nằm trong vòng elip (đang thấy trên màn hình) thì tự mờ đi, nhường cho dấu "!" trên đầu NPC.
extends Control
class_name TWFQuestGuide

const FALLBACK_ICON := preload("res://assets/ui/Man_01_HUD/02_Minimap/MM_Icon_Quest.png")
## Vùng mặt trong ảnh chân dung bán thân (tỉ lệ 0–1): tâm và bán kính cắt tròn.
const FACE_CENTER := Vector2(0.5, 0.44)
const FACE_RADIUS := 0.42
const CIRCLE_POINTS := 40

## Bán kính ngang / dọc của vòng elip (px trên khung 1920×1080).
@export var ellipse := Vector2(560, 290)
## Bán kính vòng chân dung.
@export var badge_radius := 40.0
@export var arrow_size := 24.0
@export var ring_color := Color("#F5C542")
@export var back_color := Color("#2A1E16")
@export var distance_font_size := 24
## Thời gian mờ dần / hiện dần (giây).
@export var fade_time := 0.25

var _portrait: Texture2D
var _dir := Vector2.RIGHT
var _meters := 0
var _shown := false

func _ready() -> void:
	modulate.a = 0.0
	visible = false

## Điểm này (toạ độ của lớp cha) có nằm trong vòng elip không.
func covers(p: Vector2) -> bool:
	return ((p - _center()) / ellipse).length() < 1.0

## dir: hướng tới NPC trên màn hình. portrait null = vẽ dấu "!" thay chân dung.
func point(dir: Vector2, meters: float, portrait: Texture2D) -> void:
	if not visible:
		_dir = dir.normalized()                  # vừa hiện thì đứng đúng hướng ngay, không quét ngang màn hình
	_shown = true
	visible = true
	_portrait = portrait
	_meters = roundi(meters)
	_dir = Vector2.from_angle(lerp_angle(_dir.angle(), dir.angle(), 0.2))
	position = _center() + _dir / (_dir / ellipse).length()
	queue_redraw()

func clear() -> void:
	_shown = false

func _process(delta: float) -> void:
	modulate.a = move_toward(modulate.a, 1.0 if _shown else 0.0, delta / fade_time)
	if not _shown and modulate.a <= 0.0:
		visible = false

func _center() -> Vector2:
	return (get_parent() as Control).size * 0.5

func _draw() -> void:
	var tip := _dir * (badge_radius + arrow_size + 8.0)
	var base := _dir * (badge_radius + 6.0)
	var side := _dir.orthogonal() * arrow_size * 0.75
	var tri := PackedVector2Array([tip, base + side, base - side])
	draw_colored_polygon(tri, ring_color)
	draw_polyline(PackedVector2Array([tri[0], tri[1], tri[2], tri[0]]), back_color, 3.0, true)
	draw_circle(Vector2.ZERO, badge_radius + 3.0, back_color, true, -1.0, true)
	if _portrait:
		var pts := PackedVector2Array()
		var uvs := PackedVector2Array()
		for i in CIRCLE_POINTS:
			var v := Vector2.from_angle(TAU * i / CIRCLE_POINTS)
			pts.append(v * badge_radius)
			uvs.append(FACE_CENTER + v * FACE_RADIUS)
		draw_colored_polygon(pts, Color.WHITE, uvs, _portrait)
	else:
		var s := Vector2.ONE * badge_radius * 1.6
		draw_texture_rect(FALLBACK_ICON, Rect2(-s * 0.5, s), false)
	draw_arc(Vector2.ZERO, badge_radius, 0.0, TAU, 48, ring_color, 4.0, true)
	var font := get_theme_default_font()
	var txt := "%d m" % _meters
	var w := font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, distance_font_size).x
	# Số mét nằm phía đối diện mũi tên (trên hoặc dưới chân dung) để không đè nhau.
	var y := -badge_radius - 12.0 if _dir.y > 0.3 else badge_radius + distance_font_size + 4.0
	draw_string_outline(font, Vector2(-w * 0.5, y), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, distance_font_size, 6, back_color)
	draw_string(font, Vector2(-w * 0.5, y), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, distance_font_size, Color("#F1EADB"))
