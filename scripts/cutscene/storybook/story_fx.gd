@tool
class_name StoryFx
extends Node2D

## Các hiệu ứng vẽ bằng code trong tranh Sổ chuyện (một node một kiểu):
##   RAYS     – 10 tia sáng xoay từ tâm (khế ước)
##   RIPPLES  – các vòng sóng lan ra (không gian méo đi)
##   TENTACLES– 9 xúc tu buông từ trần, lắc lư (thực thể)
##   EYE      – con mắt khổng lồ mở ra, con ngươi đảo (thực thể)
##   CROWD    – đám đông cắt giấy 2 hàng, nhấp nhô; roar: giơ tay hò reo
##   BIRDS    – đàn chim bay ngang
##   CLOUDS   – dải mây giấy trôi
enum Kind { RAYS, RIPPLES, TENTACLES, EYE, CROWD, BIRDS, CLOUDS }

@export var kind := Kind.RAYS:
	set(v):
		kind = v
		queue_redraw()
## Cường độ / độ hiện (0..1). TENTACLES: độ buông xuống. CROWD: mức hò reo.
@export_range(0, 1) var amount := 1.0:
	set(v):
		amount = v
		queue_redraw()
## EYE: độ mở mắt.
@export_range(0, 1) var open := 1.0:
	set(v):
		open = v
		queue_redraw()
@export var color := Color(0.75, 1.0, 0.82, 0.35)
@export var texture: Texture2D

var _t := 0.0

func _process(dt: float) -> void:
	_t += dt
	queue_redraw()

static func _hash(n: float) -> float:
	var s := sin(n * 127.1 + 311.7) * 43758.5453
	return s - floor(s)

static func _bez(p0: Vector2, p1: Vector2, p2: Vector2, p3: Vector2, t: float) -> Vector2:
	var u := 1.0 - t
	return u * u * u * p0 + 3.0 * u * u * t * p1 + 3.0 * u * t * t * p2 + t * t * t * p3

func _draw() -> void:
	match kind:
		Kind.RAYS: _rays()
		Kind.RIPPLES: _ripples()
		Kind.TENTACLES: _tentacles()
		Kind.EYE: _eye()
		Kind.CROWD: _crowd()
		Kind.BIRDS: _birds()
		Kind.CLOUDS: _clouds()

func _rays() -> void:
	if amount <= 0.0:
		return
	var c := color
	c.a = color.a * amount
	for k in 10:
		var a := k / 10.0 * TAU + _t * 0.6
		draw_line(Vector2.ZERO, Vector2(cos(a), sin(a)) * 700.0, c, 10.0, true)

func _ripples() -> void:
	if amount <= 0.0:
		return
	var c := color
	c.a = color.a * amount
	for k in 4:
		var r := fmod(_t * 120.0 + k * 160.0, 640.0)
		var pts := PackedVector2Array()
		for i in 65:
			var a := TAU * i / 64.0
			pts.append(Vector2(cos(a) * r, sin(a) * r * 0.8))
		draw_polyline(pts, c, 3.0, true)

func _tentacles() -> void:
	var rise := amount
	if rise <= 0.0:
		return
	for k in 9:
		var bx := 100.0 + k * 100.0
		var sway := sin(_t * 1.3 + k) * 40.0
		var tip_y := (360.0 + 60.0 * sin(_t + k)) * rise
		var a0 := Vector2(bx - 70, -20)
		var tip := Vector2(bx + sway * 0.5, tip_y)
		var lft := PackedVector2Array()
		var rgt := PackedVector2Array()
		for i in 17:
			lft.append(_bez(a0, Vector2(bx - 60 + sway, 150 * rise), Vector2(bx + 40 - sway, 260 * rise), tip, i / 16.0))
			rgt.append(_bez(Vector2(bx + 90, -20), Vector2(bx + 80, 120 * rise), Vector2(bx + 50, 240 * rise), tip, i / 16.0))
		var col := Color(0.18, 0.086, 0.274, 0.92) if k % 2 else Color(0.118, 0.047, 0.18, 0.95)
		var cols := PackedColorArray([col, col, col])
		for i in 16:   # dải tam giác (không cần tách đa giác, chịu được đường cong tự cắt)
			draw_primitive(PackedVector2Array([lft[i], lft[i + 1], rgt[i]]), cols, PackedVector2Array())
			draw_primitive(PackedVector2Array([lft[i + 1], rgt[i + 1], rgt[i]]), cols, PackedVector2Array())
		var pts := lft.duplicate()
		for i in range(15, -1, -1):
			pts.append(rgt[i])
		var line := pts.duplicate()
		line.append(pts[0])
		draw_polyline(line, Color(0.616, 1.0, 0.714, 0.25), 2.0, true)

func _eye() -> void:
	# toạ độ cục bộ: tâm mắt
	var e := PackedVector2Array()
	for i in 49:
		var a := TAU * i / 48.0
		e.append(Vector2(cos(a) * 210.0, sin(a) * 120.0))
	draw_colored_polygon(e, Color("12061e"))
	if open > 0.01:
		if texture:
			draw_texture_rect(texture, Rect2(-180, -100 * open, 360, 200 * open), false)
		var px := sin(_t * 0.7) * 30.0
		var pup := PackedVector2Array()
		for i in 33:
			var a := TAU * i / 32.0
			pup.append(Vector2(px + cos(a) * 14.0, sin(a) * 70.0 * open))
		draw_colored_polygon(pup, Color("05010a"))
	var rim := PackedVector2Array()
	for i in 65:
		var a := TAU * i / 64.0
		rim.append(Vector2(cos(a) * 175.0, sin(a) * (98.0 * open + 2.0)))
	draw_polyline(rim, Color("c39a48"), 4.0, true)

func _crowd() -> void:
	var roar := amount
	for row in 2:
		for i in 16:
			var x := 360.0 + i * 46.0 + row * 23.0
			var y := 760.0 + row * 46.0 + sin(_t * 3.0 + i * 1.7) * (2.0 + 8.0 * roar)
			var col := Color("2a120a") if row else Color("3d1d10")
			if roar > 0.0 and _hash(i + row * 20) > 0.5:
				draw_line(Vector2(x + 14, y - 30), Vector2(x + 26, y - 30 - 50 * roar), col, 9.0, true)
			draw_circle(Vector2(x, y - 52), 17.0, col)
			draw_rect(Rect2(x - 26, y - 36 + 18, 52, 72), col)
			draw_circle(Vector2(x - 8, y - 18), 18.0, col)
			draw_circle(Vector2(x + 8, y - 18), 18.0, col)
			draw_circle(Vector2(x, y - 10), 4.0, Color(1, 0.78, 0.51, 0.25))

func _birds() -> void:
	var c := Color("1c0c08")
	for k in 5:
		var x := fmod(k * 180.0 + _t * 40.0, 1100.0) - 50.0
		var y := 200.0 + k * 23.0 + sin(_t * 2.0 + k) * 10.0
		var w := 14.0 + 6.0 * sin(_t * 9.0 + k)
		var pts := PackedVector2Array()
		for i in 9:
			var tt := i / 8.0
			pts.append(_bez(Vector2(x - 16, y - w * 0.4), Vector2(x - 8, y - 6), Vector2(x - 3, y - 2), Vector2(x, y), tt))
		for i in range(1, 9):
			var tt := i / 8.0
			pts.append(_bez(Vector2(x, y), Vector2(x + 3, y - 2), Vector2(x + 8, y - 6), Vector2(x + 16, y - w * 0.4), tt))
		draw_polyline(pts, c, 4.0, true)

func _clouds() -> void:
	if texture == null:
		return
	for k in 5:
		var x := fmod(k * 260.0 + _t * 14.0, 1300.0) - 150.0
		draw_texture(texture, Vector2(x, 80.0 + k * 50.0))
