## Lá rơi trên Main Menu: lá vẽ thật (atlas MM_FX_Leaf.png, mỗi ô một lá) rơi chao lượn theo gió.
## Mỗi lá: trôi ngang theo gió + cơn gió giật, đung đưa qua lại (kiểu "lá rơi lá vàng"), xoay trong mặt phẳng
## và lật trong không gian (co trục x theo cos) nên mặt lá sáng/tối luân phiên. Lá xa nhỏ, chậm, mờ, ám màu nắng;
## lá gần to, nhanh, đậm hơn. Vẽ bằng _draw() trong một node nên rất nhẹ.
extends Node2D
class_name TWFMenuLeaves

@export var atlas: Texture2D
@export var cell_size := 128
@export var count := 18
## Vùng rơi (toạ độ cục bộ, khung 1920×1080).
@export var area := Rect2(-200, -150, 2320, 1350)
## Kích thước lá trên màn hình (pixel khung 1920×1080) ở độ xa gần nhất / xa nhất.
@export var size_near := 64.0
@export var size_far := 26.0
@export_range(0.0, 1.0) var depth_min := 0.0
@export_range(0.0, 1.0) var depth_max := 1.0
@export var wind := Vector2(55, 0)
@export var gust_strength := 70.0
@export var fall_speed := 70.0
@export var far_tint := Color(1.0, 0.88, 0.76, 0.75)
@export var near_tint := Color(0.85, 0.8, 0.72, 1.0)

var _leaves: Array[Dictionary] = []
var _cells := 1
var _t := 0.0
var _rng := RandomNumberGenerator.new()

func _ready() -> void:
	_rng.randomize()
	if atlas:
		_cells = maxi(1, atlas.get_width() / cell_size)
	for i in count:
		var l := _spawn()
		l.pos = Vector2(_rng.randf_range(area.position.x, area.end.x), _rng.randf_range(area.position.y, area.end.y))
		_leaves.append(l)

func _spawn() -> Dictionary:
	var d := _rng.randf_range(depth_min, depth_max)      # 0 = gần, 1 = xa
	var l := {
		"depth": d,
		"cell": _rng.randi() % _cells,
		"size": lerpf(size_near, size_far, d) * _rng.randf_range(0.8, 1.2),
		"fall": fall_speed * lerpf(1.25, 0.55, d) * _rng.randf_range(0.8, 1.2),
		"swing_amp": _rng.randf_range(35.0, 90.0) * lerpf(1.2, 0.6, d),
		"swing_freq": _rng.randf_range(0.6, 1.2),
		"phase": _rng.randf() * TAU,
		"rot": _rng.randf() * TAU,
		"spin": _rng.randf_range(-1.6, 1.6),
		"flip": _rng.randf() * TAU,
		"flip_speed": _rng.randf_range(1.5, 4.0) * (1 if _rng.randf() < 0.5 else -1),
	}
	# vào từ mép trên hoặc mép trái (gió thổi sang phải)
	if _rng.randf() < 0.7:
		l.pos = Vector2(_rng.randf_range(area.position.x, area.end.x - 400), area.position.y)
	else:
		l.pos = Vector2(area.position.x, _rng.randf_range(area.position.y, area.position.y + area.size.y * 0.6))
	return l

func _process(dt: float) -> void:
	_t += dt
	# gió nền + cơn gió giật chậm
	var gust := (sin(_t * 0.37) * 0.6 + sin(_t * 0.91 + 1.3) * 0.4)
	gust = maxf(gust, 0.0) * gust_strength
	for i in _leaves.size():
		var l: Dictionary = _leaves[i]
		var k: float = lerpf(1.0, 0.5, l.depth)            # thị sai: lá xa trôi chậm hơn
		var sw: float = sin(_t * l.swing_freq * TAU * 0.5 + l.phase)
		# chao lượn: khi lá lướt ngang thì rơi chậm lại
		var v := Vector2((wind.x + gust) * k + sw * l.swing_amp, l.fall * (0.65 + 0.35 * absf(sw)))
		l.pos += v * dt
		l.rot += (l.spin + sw * 0.8) * dt
		l.flip += l.flip_speed * dt * (1.0 + gust / maxf(gust_strength, 1.0))
		if l.pos.y > area.end.y or l.pos.x > area.end.x:
			_leaves[i] = _spawn()
	queue_redraw()

func _draw() -> void:
	if atlas == null:
		return
	for l in _leaves:
		var fx: float = cos(l.flip)
		var s: float = l.size
		var w: float = s * maxf(absf(fx), 0.12)
		draw_set_transform(l.pos, l.rot, Vector2(signf(fx) if fx != 0.0 else 1.0, 1.0))
		var c: Color = near_tint.lerp(far_tint, l.depth)
		var lit := 0.72 + 0.28 * absf(fx)                 # mặt lá nghiêng thì tối hơn
		if fx < 0.0:
			lit *= 0.82                                    # mặt sau lá
		c = Color(c.r * lit, c.g * lit, c.b * lit, c.a)
		var src := Rect2(l.cell * cell_size, 0, cell_size, cell_size)
		draw_texture_rect_region(atlas, Rect2(-w * 0.5, -s * 0.5, w, s), src, c)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
