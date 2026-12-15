@tool
class_name StoryGlyphRing
extends Node2D

## Vòng phép trên sàn (nhìn nghiêng): hai vòng tròn vẽ dần theo progress, 12 chữ rune xoay quanh, ngôi sao 7 cánh.
## Đặt gốc node ở tâm vòng. Dùng chất liệu cộng màu để phát sáng.
@export var radius := 300.0:
	set(v):
		radius = v
		queue_redraw()
@export var squash := 0.32
@export_range(0, 1) var progress := 1.0:
	set(v):
		progress = v
		queue_redraw()
@export var color := Color("9dffb6")
@export var runes: Texture2D

var _t := 0.0

func _process(dt: float) -> void:
	_t += dt
	if progress > 0.0:
		queue_redraw()

func _ellipse_arc(r: float, a0: float, span: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	var n := maxi(8, int(96 * span / TAU))
	for i in n + 1:
		var a := a0 + span * i / n
		pts.append(Vector2(cos(a) * r, sin(a) * r * squash))
	return pts

func _draw() -> void:
	if progress <= 0.001:
		return
	var span := progress * TAU
	var outer := _ellipse_arc(radius, -PI / 2, span)
	var inner := _ellipse_arc(radius * 0.78, PI / 2, span)
	for pass_i in 2:   # lớp 0: quầng mờ rộng, lớp 1: nét chính
		var c := color
		c.a = 0.22 if pass_i == 0 else 1.0
		var w := 1.0 if pass_i == 1 else 4.0
		draw_polyline(outer, c, 4.0 * w, true)
		draw_polyline(inner, c, 2.0 * w, true)
		for k in 7:
			if float(k) / 7.0 > progress:
				break
			var a := k * 3 * TAU / 7.0 - PI / 2 + _t * 0.2
			var b := (k + 1) * 3 * TAU / 7.0 - PI / 2 + _t * 0.2
			var r := radius * 0.76
			draw_line(Vector2(cos(a) * r, sin(a) * r * squash), Vector2(cos(b) * r, sin(b) * r * squash), c, 2.0 * w, true)
	if runes:
		for i in 12:
			if float(i) / 12.0 > progress:
				continue
			var a := i / 12.0 * TAU + _t * 0.4
			var p := Vector2(cos(a) * radius * 0.89, sin(a) * radius * 0.89 * squash)
			draw_texture_rect_region(runes, Rect2(p - Vector2(24, 14), Vector2(48, 29)), Rect2(i * 48, 0, 48, 48), color)
