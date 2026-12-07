class_name TWFFishingGauge
extends Control

## Vòng Gauge 360° của minigame câu cá, vẽ bằng _draw (khung thiết kế 1920×1080).
## Góc: 0 = vị trí 6 giờ (đáy), tăng theo chiều kim đồng hồ.
## Chỉ hiển thị — dữ liệu do TWFFishingUI đổ vào.

@export var radius: float = 110.0
@export var ring_width: float = 26.0
@export var backdrop_color := Color(0.03, 0.04, 0.05, 0.6)
@export var track_color := Color(0.16, 0.17, 0.19, 0.9)
@export var tick_color := Color(0.85, 0.9, 0.92, 0.35)
@export var fill_color := Color(0.85, 0.95, 1.0, 0.12)
@export var zone_color := Color(0.42, 1.0, 0.36, 1.0)
@export var zone_active_color := Color(1.0, 0.86, 0.25, 1.0)
@export var needle_color := Color(1.0, 0.97, 0.88, 1.0)
@export var bite_color := Color(1.0, 0.72, 0.2, 1.0)
@export var warning_color := Color(1.0, 0.25, 0.2, 1.0)
## Thời gian Target Zone "mọc" ra khi xuất hiện / đổi vị trí (giây).
@export var zone_grow_time: float = 0.25

var needle: float = 0.0
var needle_max: float = 350.0
var zone_center: float = 180.0
var zone_width: float = 0.0
var in_zone: bool = false
## < 0: ẩn vòng đếm ngược giật cần.
var bite_ratio: float = -1.0
var warning: bool = false

var _t: float = 0.0
var _flash_color := Color.WHITE
var _flash: float = 0.0
var _zone_grow: float = 1.0


func _ready() -> void:
	pivot_offset = size * 0.5


func flash(color: Color) -> void:
	_flash_color = color
	_flash = 1.0


## Cho Target Zone mọc lại từ 0 (khi mới hiện hoặc đổi vị trí sau mỗi phase).
func grow_zone() -> void:
	_zone_grow = 0.0


func _process(delta: float) -> void:
	_t += delta
	_flash = move_toward(_flash, 0.0, delta * 2.5)
	if zone_grow_time > 0.0:
		_zone_grow = move_toward(_zone_grow, 1.0, delta / zone_grow_time)
	queue_redraw()


static func _to_screen(deg: float) -> float:
	return PI * 0.5 + deg_to_rad(deg)


static func _segments(deg: float) -> int:
	return maxi(4, int(absf(deg) / 4.0))


func _radial(c: Vector2, deg: float, r0: float, r1: float, color: Color, width: float) -> void:
	var dir := Vector2.from_angle(_to_screen(deg))
	draw_line(c + dir * r0, c + dir * r1, color, width, true)


func _draw() -> void:
	var c := size * 0.5
	var inner := radius - ring_width * 0.5
	var outer := radius + ring_width * 0.5

	draw_circle(c, outer + 14.0, backdrop_color)

	# Vòng nền (nháy đỏ khi sắp hết giờ)
	var track := track_color
	if warning:
		track = track.lerp(warning_color, (0.5 + 0.5 * sin(_t * 14.0)) * 0.75)
	draw_arc(c, radius, 0.0, TAU, 96, track, ring_width, true)

	# Phần kim đã đi qua
	if needle > 0.5:
		draw_arc(c, radius, _to_screen(0.0), _to_screen(needle), _segments(needle), fill_color, ring_width, true)

	# Target Zone: lớp glow rộng + lõi sáng + 2 mép
	if zone_width > 0.0:
		var grow := ease(_zone_grow, 0.4)
		var w := zone_width * grow
		var col := zone_active_color if in_zone else zone_color
		var pulse := 0.5 + 0.5 * sin(_t * (10.0 if in_zone else 4.0))
		var a0 := zone_center - w * 0.5
		var a1 := zone_center + w * 0.5
		var seg := _segments(w)
		draw_arc(c, radius, _to_screen(a0), _to_screen(a1), seg,
			Color(col, 0.16 + 0.14 * pulse), ring_width + 20.0, true)
		draw_arc(c, radius, _to_screen(a0), _to_screen(a1), seg,
			Color(col, 0.85 + 0.15 * pulse), ring_width, true)
		var edge := Color(1.0, 1.0, 1.0, 0.9)
		_radial(c, a0, inner - 3.0, outer + 3.0, edge, 2.5)
		_radial(c, a1, inner - 3.0, outer + 3.0, edge, 2.5)

	# Vạch chia
	for i in 36:
		var long := i % 3 == 0
		_radial(c, float(i) * 10.0, inner + 2.0, inner + (11.0 if long else 5.5), tick_color, 2.5 if long else 1.5)

	# Vạch xuất phát (6 giờ) và điểm dừng
	_radial(c, 0.0, inner - 6.0, outer + 6.0, Color(needle_color, 0.95), 4.0)
	_radial(c, needle_max, inner - 3.0, outer + 3.0, Color(needle_color, 0.45), 2.5)

	# Vòng đếm ngược giật cần
	if bite_ratio >= 0.0:
		var deg := 360.0 * clampf(bite_ratio, 0.0, 1.0)
		if deg > 0.5:
			var bite_pulse := 0.75 + 0.25 * sin(_t * 16.0)
			draw_arc(c, outer + 8.0, _to_screen(0.0), _to_screen(deg), _segments(deg),
				Color(bite_color, bite_pulse), 5.5, true)

	# Kim chỉ thị
	var dir := Vector2.from_angle(_to_screen(needle))
	var tip := c + dir * (outer + 5.0)
	var base := c + dir * (inner - 16.0)
	draw_line(base, tip, Color(needle_color, 0.25), 12.0, true)
	draw_line(base, tip, needle_color, 4.5, true)
	draw_circle(tip, 6.0, needle_color)

	# Flash phản hồi (đổi phase / thành công / thất bại)
	if _flash > 0.0:
		draw_arc(c, radius, 0.0, TAU, 96, Color(_flash_color, 0.75 * _flash), ring_width + 26.0 * _flash, true)
