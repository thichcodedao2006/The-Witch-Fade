class_name ChargeArc
extends CanvasLayer

## Thanh tụ lực hình vòng cung trên đầu nhân vật. UI 2D vẽ trên màn hình, bám theo vị trí 3D của target.
## Skill tụ lực tạo trong charge_begin(), gọi set_ratio(0..1) mỗi frame, queue_free() khi thả / hủy.
## Đầy từ trái sang phải qua các nấc (ticks); lên nấc thì thanh nảy nhẹ; đầy thì nảy liên tục và nhấp nháy.

## Bán kính và độ dày cung (pixel màn hình). Chỉ là báo hiệu nhỏ, không cần to.
@export var radius := 16.0
@export var thickness := 3.0
## Viền tối quanh cung (pixel mỗi bên).
@export var outline := 1.0
## Độ mở của cung (độ), đối xứng qua đỉnh đầu.
@export var arc_degrees := 110.0
## Các nấc chia trên thanh (tỉ lệ 0..1).
@export var ticks: PackedFloat32Array = PackedFloat32Array([1.0 / 3.0, 2.0 / 3.0])
## Khi đầy: biên độ nảy (tỉ lệ kích thước) và số lần nảy mỗi giây.
@export var full_bounce := 0.18
@export var full_bounce_rate := 14.0

@export_group("Màu")
@export var outline_color := Color8(48, 10, 12, 230)
@export var back_color := Color8(40, 30, 32, 190)
## Màu phần đã tụ theo nấc: dưới nấc 1, tới nấc 2, tới đầy.
@export var tier_colors: Array[Color] = [Color8(236, 98, 28), Color8(250, 160, 44), Color8(255, 218, 96)]
@export var full_color := Color8(255, 246, 206)

var target: Node3D
## Độ cao điểm neo trên chân target (m).
var height := 3.0
var ratio := 0.0

var _canvas: Control
var _tier := 0
var _pop := 0.0
var _full_time := 0.0

func _ready() -> void:
	layer = 5                                    # dưới HUD (10) và hộp thoại
	_canvas = Control.new()
	_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_canvas.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_canvas)
	_canvas.draw.connect(_draw_arc)

func setup(p_target: Node3D, p_height: float) -> void:
	target = p_target
	height = p_height

func set_ratio(k: float) -> void:
	ratio = clampf(k, 0.0, 1.0)
	var tier := 0
	for t in ticks:
		if ratio >= t - 0.001:
			tier += 1
	if ratio >= 0.999:
		tier += 1
	if tier > _tier:
		_pop = 1.0                               # nảy nhẹ khi lên nấc
	_tier = tier

func _process(delta: float) -> void:
	_pop = move_toward(_pop, 0.0, delta * 6.0)
	_full_time = _full_time + delta if ratio >= 0.999 else 0.0
	if _canvas:
		_canvas.queue_redraw()

func _draw_arc() -> void:
	if not is_instance_valid(target):
		return
	var cam := _canvas.get_viewport().get_camera_3d()
	if cam == null:
		return
	var p3 := target.global_position + Vector3.UP * height
	if cam.is_position_behind(p3):
		return
	var c := cam.unproject_position(p3)
	var s := 1.0 + 0.12 * _pop
	if ratio >= 0.999:                           # đầy: nảy liên tục, nhích lên một chút mỗi nhịp
		var b := absf(sin(_full_time * full_bounce_rate * PI))
		s += full_bounce * b
		c.y -= 2.0 * b
	var r := radius * s
	var w := thickness * s
	var half := deg_to_rad(arc_degrees) * 0.5
	var a0 := -PI * 0.5 - half                   # đỉnh cung ở -PI/2 (thẳng lên trên)
	var a1 := -PI * 0.5 + half
	var seg := 24
	_canvas.draw_arc(c, r, a0, a1, seg, outline_color, w + outline * 2.0, false)
	_canvas.draw_arc(c, r, a0, a1, seg, back_color, w, false)
	if ratio > 0.0:
		_canvas.draw_arc(c, r, a0, lerpf(a0, a1, ratio), seg, _fill_color(), w, false)
	for t in ticks:
		var a := lerpf(a0, a1, t)
		var dir := Vector2(cos(a), sin(a))
		_canvas.draw_line(c + dir * (r - w * 0.5 - outline), c + dir * (r + w * 0.5 + outline),
			outline_color, 1.0, false)

func _fill_color() -> Color:
	if ratio >= 0.999:
		var t := 0.5 + 0.5 * sin(_full_time * 36.0)
		return tier_colors.back().lerp(full_color, t) if not tier_colors.is_empty() else full_color
	if tier_colors.is_empty():
		return full_color
	return tier_colors[clampi(_tier, 0, tier_colors.size() - 1)]
