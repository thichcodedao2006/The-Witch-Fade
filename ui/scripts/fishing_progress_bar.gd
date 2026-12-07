class_name TWFFishingProgressBar
extends Control

## Thanh tiến trình kéo cá: dải màu tăng dần theo tiến trình, giá trị hiển thị trôi mượt.

@export var gradient: Gradient
@export var bg_color := Color(0.06, 0.07, 0.08, 0.85)
@export var border_color := Color(0.85, 0.9, 0.92, 0.5)
@export var border_width: float = 3.0
## Số lát màu dùng để vẽ dải gradient.
@export_range(8, 128, 1) var slices: int = 48
## Độ "đuổi" của giá trị hiển thị về giá trị thật (càng lớn càng nhanh).
@export var smoothing: float = 12.0

var value: float = 0.0
var _shown: float = 0.0


func _ready() -> void:
	if gradient == null:
		gradient = Gradient.new()
		gradient.offsets = PackedFloat32Array([0.0, 0.5, 1.0])
		gradient.colors = PackedColorArray([
			Color(1.0, 0.36, 0.3), Color(1.0, 0.84, 0.3), Color(0.42, 1.0, 0.45),
		])


func set_value(v: float, instant: bool = false) -> void:
	value = clampf(v, 0.0, 1.0)
	if instant:
		_shown = value
		queue_redraw()


func current_color() -> Color:
	return gradient.sample(value)


func _process(delta: float) -> void:
	if absf(_shown - value) < 0.0005:
		return
	_shown = lerpf(_shown, value, 1.0 - exp(-smoothing * delta))
	queue_redraw()


func _draw() -> void:
	var rect := Rect2(Vector2.ZERO, size)
	draw_rect(rect, bg_color)

	var pad := border_width + 2.0
	var inner := rect.grow(-pad)
	var fill_w := inner.size.x * _shown
	if fill_w > 0.0:
		var slice_w := inner.size.x / float(slices)
		var x := 0.0
		while x < fill_w:
			var w := minf(slice_w, fill_w - x)
			var col := gradient.sample((x + w * 0.5) / inner.size.x)
			draw_rect(Rect2(inner.position + Vector2(x, 0.0), Vector2(w, inner.size.y)), col)
			x += slice_w
		# Vệt sáng mặt trên
		draw_rect(Rect2(inner.position, Vector2(fill_w, inner.size.y * 0.3)), Color(1.0, 1.0, 1.0, 0.18))

	draw_rect(rect, border_color, false, border_width)
