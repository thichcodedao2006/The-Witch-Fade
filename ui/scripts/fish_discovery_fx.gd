class_name TWFFishDiscoveryFX
extends Control

## Lớp vẽ hiệu ứng cho thẻ "Loài mới" (không cần texture ngoài):
## - GLOW: vầng sáng & tia xoay chậm phía sau thẻ cá Cực hiếm.
## - SHINE: vệt sáng quét chéo ngang mặt thẻ khi thẻ dừng lại.
## - SPARKLES: hạt lấp lánh hình thoi bay quanh thẻ + tia nổ khi mỗi sao bật lên.

enum Mode {
	GLOW,
	SHINE,
	SPARKLES,
}

@export var fx_mode: Mode = Mode.SPARKLES
@export var accent_color := Color(0.45, 0.98, 0.72, 1.0)
@export_range(4, 24, 1) var ray_count: int = 12
@export var glow_rot_speed: float = 0.45
@export_range(4, 24, 1) var ambient_sparkle_count: int = 10

var _t: float = 0.0
var _shine_t: float = -1.0
var _shine_dur: float = 0.55
var _ambient: Array[Dictionary] = []
var _bursts: Array[Dictionary] = []


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	if fx_mode == Mode.SPARKLES:
		_seed_ambient()


func trigger_shine(duration: float = 0.55) -> void:
	_shine_dur = maxf(duration, 0.1)
	_shine_t = 0.0
	queue_redraw()


func reset_sparkles() -> void:
	_bursts.clear()
	_seed_ambient()
	queue_redraw()


func emit_burst(local_pos: Vector2, color: Color, count: int = 7) -> void:
	for i in count:
		var ang := TAU * (float(i) / float(count)) + randf_range(-0.28, 0.28)
		var spd := randf_range(75.0, 155.0)
		_bursts.append({
			"pos": local_pos,
			"vel": Vector2.from_angle(ang) * spd,
			"life": 0.0,
			"max_life": randf_range(0.35, 0.58),
			"size": randf_range(6.0, 12.0),
			"color": color,
		})
	queue_redraw()


func _process(delta: float) -> void:
	if not visible:
		return
	_t += delta
	match fx_mode:
		Mode.GLOW:
			queue_redraw()
		Mode.SHINE:
			if _shine_t >= 0.0:
				_shine_t += delta / _shine_dur
				if _shine_t > 1.35:
					_shine_t = -1.0
				queue_redraw()
		Mode.SPARKLES:
			_step_bursts(delta)
			queue_redraw()


func _step_bursts(delta: float) -> void:
	for i in range(_bursts.size() - 1, -1, -1):
		var b: Dictionary = _bursts[i]
		b["life"] = float(b["life"]) + delta
		if float(b["life"]) >= float(b["max_life"]):
			_bursts.remove_at(i)
			continue
		var vel: Vector2 = b["vel"]
		b["pos"] = Vector2(b["pos"]) + vel * delta
		b["vel"] = vel * maxf(0.0, 1.0 - delta * 4.5)


func _seed_ambient() -> void:
	_ambient.clear()
	var w := maxf(size.x, 420.0)
	var h := maxf(size.y, 560.0)
	for i in ambient_sparkle_count:
		# Phân bố quanh viền thẻ (tránh che chính giữa ảnh cá)
		var side := i % 4
		var p := Vector2.ZERO
		match side:
			0: p = Vector2(randf_range(8.0, 58.0), randf_range(30.0, h - 110.0))
			1: p = Vector2(randf_range(w - 58.0, w - 8.0), randf_range(30.0, h - 110.0))
			2: p = Vector2(randf_range(40.0, w - 40.0), randf_range(6.0, 58.0))
			_: p = Vector2(randf_range(40.0, w - 40.0), randf_range(h - 140.0, h - 75.0))
		_ambient.append({
			"base": p,
			"phase": randf_range(0.0, TAU),
			"speed": randf_range(1.6, 3.0),
			"size": randf_range(7.0, 14.0),
			"hollow": (i % 3 == 0),
			"drift": randf_range(6.0, 14.0),
		})


func _draw() -> void:
	match fx_mode:
		Mode.GLOW:
			_draw_glow()
		Mode.SHINE:
			_draw_shine()
		Mode.SPARKLES:
			_draw_sparkles()


func _draw_glow() -> void:
	var c := size * 0.5
	var pulse := 0.86 + 0.14 * sin(_t * 2.4)
	var base_r := minf(size.x, size.y) * 0.44
	draw_circle(c, base_r * 0.95 * pulse, Color(accent_color, 0.10))
	draw_circle(c, base_r * 0.68 * pulse, Color(accent_color, 0.15))

	var rot := _t * glow_rot_speed
	for i in ray_count:
		var a := rot + TAU * float(i) / float(ray_count)
		var spread := 0.10 if (i % 2 == 0) else 0.06
		var length := base_r * (1.18 if (i % 2 == 0) else 0.92) * pulse
		var pts := PackedVector2Array([
			c,
			c + Vector2.from_angle(a - spread) * length,
			c + Vector2.from_angle(a + spread) * length,
		])
		var col := Color(accent_color, 0.18 if (i % 2 == 0) else 0.10)
		draw_colored_polygon(pts, col)


func _draw_shine() -> void:
	if _shine_t < 0.0:
		return
	var w := size.x
	var h := size.y
	var cx := lerpf(-w * 0.45, w * 1.45, _shine_t)
	var skew := h * 0.32
	var alpha := sin(clampf(_shine_t, 0.0, 1.0) * PI)
	_draw_band(cx, skew, 96.0, h, Color(1.0, 1.0, 1.0, 0.24 * alpha))
	_draw_band(cx + 12.0, skew, 34.0, h, Color(1.0, 1.0, 1.0, 0.42 * alpha))


func _draw_band(cx: float, skew: float, band_w: float, h: float, col: Color) -> void:
	var half := band_w * 0.5
	var pts := PackedVector2Array([
		Vector2(cx - half + skew, 0.0),
		Vector2(cx + half + skew, 0.0),
		Vector2(cx + half - skew, h),
		Vector2(cx - half - skew, h),
	])
	draw_colored_polygon(pts, col)


func _draw_sparkles() -> void:
	for s in _ambient:
		var phase := _t * float(s["speed"]) + float(s["phase"])
		var tw := 0.5 + 0.5 * sin(phase)
		if tw < 0.08:
			continue
		var pos := Vector2(s["base"]) + Vector2(0.0, -sin(phase * 0.5) * float(s["drift"]))
		var r := float(s["size"]) * (0.45 + 0.55 * tw)
		var col := Color(1.0, 0.99, 0.94, 0.9 * tw) if not bool(s["hollow"]) else Color(accent_color, 0.85 * tw)
		if bool(s["hollow"]):
			_draw_hollow_diamond(pos, r, col, 2.5)
		else:
			_draw_four_point_star(pos, r, col)

	for b in _bursts:
		var ratio := clampf(1.0 - float(b["life"]) / float(b["max_life"]), 0.0, 1.0)
		var r := float(b["size"]) * (0.3 + 0.7 * ratio)
		var col := Color(Color(b["color"]), ratio)
		_draw_four_point_star(Vector2(b["pos"]), r, col)


func _draw_four_point_star(c: Vector2, r: float, col: Color) -> void:
	var m := r * 0.3
	var pts := PackedVector2Array([
		c + Vector2(0.0, -r),
		c + Vector2(m, -m),
		c + Vector2(r, 0.0),
		c + Vector2(m, m),
		c + Vector2(0.0, r),
		c + Vector2(-m, m),
		c + Vector2(-r, 0.0),
		c + Vector2(-m, -m),
	])
	draw_colored_polygon(pts, col)


func _draw_hollow_diamond(c: Vector2, r: float, col: Color, width: float) -> void:
	var pts := PackedVector2Array([
		c + Vector2(0.0, -r),
		c + Vector2(r, 0.0),
		c + Vector2(0.0, r),
		c + Vector2(-r, 0.0),
		c + Vector2(0.0, -r),
	])
	draw_polyline(pts, col, width, true)
