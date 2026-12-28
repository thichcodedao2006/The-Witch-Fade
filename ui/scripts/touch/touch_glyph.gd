class_name TWFTouchGlyph
extends Control
## Hình nét đơn giản trên nút cảm ứng: lướt né, ba gạch, dấu X.

enum Shape { DASH, MENU, CROSS }

@export var shape := Shape.DASH:
	set(v):
		shape = v
		queue_redraw()
@export var color := Color("#E4D6A9"):
	set(v):
		color = v
		queue_redraw()
@export var line_width := 7.0

func _draw() -> void:
	var s := size
	match shape:
		Shape.DASH:
			for x in [0.0, 0.42]:
				var tip := Vector2(s.x * (x + 0.58), s.y * 0.5)
				_line([Vector2(s.x * (x + 0.22), 0.0), tip, Vector2(s.x * (x + 0.22), s.y)])
			_line([Vector2(0.0, s.y * 0.5), Vector2(s.x, s.y * 0.5)])
		Shape.MENU:
			for k in [0.0, 0.5, 1.0]:
				_line([Vector2(0.0, s.y * k), Vector2(s.x, s.y * k)])
		Shape.CROSS:
			_line([Vector2.ZERO, s])
			_line([Vector2(s.x, 0.0), Vector2(0.0, s.y)])

## Nét có đầu tròn.
func _line(points: Array[Vector2]) -> void:
	draw_polyline(PackedVector2Array(points), color, line_width, true)
	for p in points:
		draw_circle(p, line_width * 0.5, color, true, -1.0, true)
