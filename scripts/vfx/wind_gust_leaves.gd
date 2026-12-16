class_name WindGustLeaves
extends CanvasLayer

## Một cơn gió thổi lá bay vụt qua ngay trước ống kính (lớp phủ 2D, tự hủy khi chạy xong).
## - Lá có "độ sâu": lá sát ống kính to, tối (ngược sáng), bay nhanh; lá xa nhỏ, sáng, bay chậm hơn.
## - Mỗi lá vừa bị gió cuốn ngang màn hình vừa chao lượn lên xuống và lật xoay theo nhịp riêng.
## - Kèm vài vệt gió mảnh lướt ngang theo cơn gió.
## Lá dùng lại sprite lá MH-LEAF của Mộc Hươu (đầu lá + vệt đuôi), xoay theo hướng bay.
##
## Dùng: WindGustLeaves.blow(self)        # gió thổi từ trái sang phải
##       WindGustLeaves.blow(self, -1)    # từ phải sang trái

const LEAF_FRAMES_PATH := "res://assets/monsters/moc/wood_stag/vfx_mh/MH-LEAF_p1_frames.tres"
## Đầu lá lệch so với tâm khung (vfx_mh.json: offset -11.5, 0).
const LEAF_OFFSET := Vector2(-11.5, 0.0)

@export var leaf_frames: SpriteFrames
## 1 = trái → phải, -1 = phải → trái.
@export var direction := 1
## Độ dài cơn gió (giây): lá xuất hiện trong spawn_window × duration đầu, bay hết khỏi màn hình thì tự hủy.
@export var duration := 1.1
@export var leaf_count := 20
## Lá xuất hiện rải trong khoảng này của cơn gió (tỉ lệ duration), tạo cảm giác gió giật dồn dập.
@export_range(0.0, 1.0, 0.05) var spawn_window := 0.4
## Độ phóng to của lá xa nhất / gần ống kính nhất.
@export var scale_far := 1.5
@export var scale_near := 5.0
## Tốc độ bay ngang (số lần chiều rộng màn hình mỗi giây) của lá xa / gần.
@export var speed_far := 1.35
@export var speed_near := 2.8
## Màu lá xa (sáng) và lá sát ống kính (tối, ngược sáng).
@export var tint_far := Color(1.0, 1.0, 1.0, 0.95)
@export var tint_near := Color(0.24, 0.33, 0.23, 0.95)
## Gió hơi chếch (px màn hình theo trục dọc mỗi giây, + = đi xuống).
@export var drift_y := 60.0
## Tỉ lệ lá bay ở dải trên / dưới màn hình (chừa khoảng giữa cho nhân vật chính); lá càng gần càng dạt ra mép.
@export_range(0.0, 1.0, 0.05) var edge_bias := 0.7
## Biên độ lật xoay quanh hướng bay (radian).
@export var tumble_max := 0.35
@export var streak_count := 7
@export var streak_color := Color(0.9, 1.0, 0.9, 0.45)

class GustLeaf:
	var node: AnimatedSprite2D
	var depth := 0.0
	var born := 0.0
	var y0 := 0.0
	var speed := 1.0
	var flutter_amp := 20.0
	var flutter_freq := 4.0
	var flutter_phase := 0.0
	var tumble := 0.0
	var prev := Vector2.ZERO

class GustStreak:
	var line: Line2D
	var born := 0.0
	var y0 := 0.0
	var speed := 1.0
	var length := 200.0
	var wave := 10.0
	var phase := 0.0

var _root: Control
var _leaves: Array[GustLeaf] = []
var _streaks: Array[GustStreak] = []
var _t := 0.0
var _size := Vector2(1280.0, 720.0)


## Tạo một cơn gió thổi lá qua trước camera, gắn vào parent (thường là controller cutscene).
static func blow(parent: Node, dir := 1, time := 1.1) -> WindGustLeaves:
	var w := WindGustLeaves.new()
	w.direction = 1 if dir >= 0 else -1
	w.duration = time
	parent.add_child(w)
	return w


func _ready() -> void:
	layer = 19                               # trên HUD (10), dưới dải đen Letterbox (20), hộp thoại và chớp màn
	if leaf_frames == null:
		leaf_frames = load(LEAF_FRAMES_PATH) as SpriteFrames
	_size = get_viewport().get_visible_rect().size
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)

	for i in streak_count:
		var s := GustStreak.new()
		s.born = randf() * duration * spawn_window
		s.y0 = randf_range(0.1, 0.9) * _size.y
		s.speed = randf_range(1.6, 2.4)
		s.length = randf_range(0.12, 0.3) * _size.x
		s.wave = randf_range(4.0, 14.0)
		s.phase = randf() * TAU
		s.line = Line2D.new()
		s.line.width = randf_range(1.5, 3.0)
		s.line.default_color = streak_color
		s.line.begin_cap_mode = Line2D.LINE_CAP_ROUND
		s.line.end_cap_mode = Line2D.LINE_CAP_ROUND
		var g := Gradient.new()
		g.colors = PackedColorArray([Color(1, 1, 1, 0.0), Color(1, 1, 1, 1.0), Color(1, 1, 1, 0.0)])
		g.offsets = PackedFloat32Array([0.0, 0.7, 1.0])
		s.line.gradient = g
		s.line.visible = false
		_root.add_child(s.line)
		_streaks.append(s)

	# Lá xa thêm trước (vẽ dưới), lá gần thêm sau (vẽ đè lên)
	var depths: Array[float] = []
	for i in leaf_count:
		depths.append(pow(randf(), 1.6))     # đa số lá ở xa, ít lá sát ống kính
	depths.sort()
	for d in depths:
		var lf := GustLeaf.new()
		lf.depth = d
		lf.born = randf() * duration * spawn_window
		lf.y0 = _pick_row(d) * _size.y
		lf.speed = lerpf(speed_far, speed_near, d) * randf_range(0.85, 1.15)
		lf.flutter_amp = lerpf(12.0, 60.0, d) * randf_range(0.6, 1.3)
		lf.flutter_freq = randf_range(2.5, 6.0)
		lf.flutter_phase = randf() * TAU
		lf.tumble = randf_range(-tumble_max, tumble_max)
		var spr := AnimatedSprite2D.new()
		spr.sprite_frames = leaf_frames
		spr.offset = LEAF_OFFSET
		spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		spr.scale = Vector2.ONE * lerpf(scale_far, scale_near, d)
		spr.modulate = tint_far.lerp(tint_near, d)
		spr.visible = false
		if direction < 0:
			spr.flip_v = true                # lật để mặt lá không bị úp ngược khi bay sang trái
		if leaf_frames and leaf_frames.has_animation(&"play"):
			spr.play(&"play")
			spr.frame = randi() % maxi(leaf_frames.get_frame_count(&"play"), 1)
		_root.add_child(spr)
		lf.node = spr
		_leaves.append(lf)


## Hàng (0..1 theo chiều cao màn hình) cho một lá ở độ sâu d: phần lớn dạt lên dải trên / dưới,
## lá càng sát ống kính càng ra sát mép để không che chủ thể giữa khung hình.
func _pick_row(d: float) -> float:
	if randf() >= edge_bias:
		return randf_range(0.3, 0.7)
	var inner := lerpf(0.36, 0.2, d)
	var outer := lerpf(0.04, -0.06, d)
	var r := randf_range(outer, inner)
	return r if randf() < 0.5 else 1.0 - r


func _process(delta: float) -> void:
	_t += delta
	var margin := _size.x * 0.15
	var pending := false
	for lf in _leaves:
		var age := _t - lf.born
		if age < 0.0:
			pending = true
			continue
		var x := -margin + age * lf.speed * _size.x
		if direction < 0:
			x = _size.x - x
		var y := lf.y0 + age * drift_y * lerpf(0.6, 1.4, lf.depth) \
			+ sin(age * lf.flutter_freq * TAU * 0.5 + lf.flutter_phase) * lf.flutter_amp
		var p := Vector2(x, y)
		var node := lf.node
		node.visible = x > -margin * 2.0 and x < _size.x + margin * 2.0
		if age * lf.speed * _size.x < _size.x + margin * 2.0:
			pending = true
		node.position = p
		var vel := p - lf.prev
		if age > delta and vel.length_squared() > 0.01:
			# Bay theo hướng gió, chao lật theo nhịp riêng của từng lá
			node.rotation = vel.angle() + sin(age * lf.flutter_freq * TAU * 0.25) * lf.tumble
		lf.prev = p

	for s in _streaks:
		var age := _t - s.born
		if age < 0.0:
			continue
		var head := -s.length + age * s.speed * _size.x
		var pts := PackedVector2Array()
		for i in 8:
			var k := float(i) / 7.0
			var x := head - s.length * (1.0 - k)
			var y := s.y0 + age * drift_y + sin(x * 0.012 + s.phase) * s.wave
			pts.append(Vector2(x if direction > 0 else _size.x - x, y))
		s.line.points = pts
		s.line.visible = head - s.length < _size.x + margin
		if s.line.visible:
			pending = true

	# Tự hủy khi lá & vệt gió cuối cùng đã bay khỏi màn hình (chặn trên phòng khi lỗi)
	if (not pending and _t > duration * spawn_window) or _t > duration * 4.0:
		queue_free()
