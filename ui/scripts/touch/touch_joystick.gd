class_name TWFTouchJoystick
extends TWFTouchButton
## Cần di chuyển. Đẩy sát viền để chạy nhanh.

## direction: hướng đi (độ dài 1, hoặc ZERO khi thả). running: núm đã chạm viền.
signal moved(direction: Vector2, running: bool)

const KNOB_TOP := Color("#4B3324")
const KNOB_BOTTOM := Color("#1D1611")

## Núm đi xa nhất chừng này so với tâm.
@export var knob_travel := 122.0
@export var knob_radius := 80.0
## Kéo dưới mức này thì chưa đi (tránh rung tay).
@export var dead_zone := 22.0
## Kéo quá mức này thì chạy.
@export var run_distance := 110.0
@export var base_color := Color(0.059, 0.051, 0.043, 0.55)
@export var rim_color := Color("#9A7B58")
@export var run_color := Color("#EBC27A")

var _offset := Vector2.ZERO
var _running := false

func press(screen_pos: Vector2) -> void:
	is_held = true
	drag(screen_pos)

func drag(screen_pos: Vector2) -> void:
	_offset = to_offset(screen_pos)
	_running = _offset.length() >= run_distance
	moved.emit(Vector2.ZERO if _offset.length() < dead_zone else _offset.normalized(), _running)
	queue_redraw()

func release() -> void:
	is_held = false
	_offset = Vector2.ZERO
	_running = false
	moved.emit(Vector2.ZERO, false)
	queue_redraw()

func _draw() -> void:
	var c := size * 0.5
	var r := radius()
	draw_circle(c, r, base_color, true, -1.0, true)
	draw_arc(c, r + 2.0, 0.0, TAU, 64, Color(EDGE_COLOR, 0.7), 5.0, true)
	draw_arc(c, r - 2.0, 0.0, TAU, 64, run_color if _running else rim_color, 6.0 if _running else 4.0, true)
	draw_arc(c, knob_travel, 0.0, TAU, 64, Color(rim_color, 0.5), 4.0, true)
	for i in 4:
		var d := Vector2.from_angle(PI * 0.5 * i)
		var side := d.orthogonal() * 16.0
		draw_colored_polygon(PackedVector2Array([c + d * (r - 19.0), c + d * (r - 41.0) + side,
			c + d * (r - 41.0) - side]), run_color if _running else rim_color)
	var k := c + _offset.limit_length(knob_travel)
	draw_circle(k, knob_radius, KNOB_BOTTOM, true, -1.0, true)
	draw_circle(k - Vector2(0.0, knob_radius * 0.12), knob_radius * 0.7, KNOB_BOTTOM.lerp(KNOB_TOP, 0.55), true, -1.0, true)
	draw_circle(k - Vector2(0.0, knob_radius * 0.18), knob_radius * 0.45, KNOB_TOP, true, -1.0, true)
	_draw_disc_texture(RING, k, knob_radius, Vector2.ONE)
