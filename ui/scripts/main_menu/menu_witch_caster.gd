## Nhân vật chính trên Main Menu: tranh bán thân vẽ tay (painterly), hai tay xoè quanh quả cầu lửa trước ngực,
## mắt nhìn chăm chú vào ngọn lửa. Tranh đã lật để nhân vật quay về phía menu.
## Chuyển động: thở nhẹ (co giãn quanh mép dưới), lắc rất nhẹ; lửa thật (particles) chồng lên lửa vẽ,
## lớn dần lúc mở màn rồi bập bùng, bắn tia lửa tí tách; ánh lửa hắt lên người nhấp nháy theo.
## Gốc node = điểm giữa mép dưới của tranh (đặt ở mép dưới màn hình).
@tool
extends Node2D
class_name TWFMenuCaster

## Toạ độ trong ảnh MM_Hero_Caster.png (pixel ảnh gốc).
@export var bottom_point := Vector2(512, 1280):
	set(v):
		bottom_point = v
		_layout()
## Tâm quả cầu lửa vẽ trong tranh.
@export var orb_point := Vector2(328, 628):
	set(v):
		orb_point = v
		_layout()
@export var start_delay := 0.4
@export var breathe_amount := 0.004
@export var sway_degrees := 0.25

@onready var art: Sprite2D = $Art
@onready var orb: Node2D = $FireOrb

var _t := 0.0

func _ready() -> void:
	_layout()
	if Engine.is_editor_hint():
		return
	orb.scale = Vector2.ZERO
	orb.modulate.a = 0.0

func _layout() -> void:
	if not is_node_ready():
		return
	art.centered = false
	art.offset = -bottom_point
	orb.position = orb_point - bottom_point

func _process(dt: float) -> void:
	if Engine.is_editor_hint():
		return
	_t += dt
	# thở + lắc nhẹ quanh mép dưới
	var br := sin(_t * 1.7)
	art.scale = Vector2(1.0 - breathe_amount * 0.4 * br, 1.0 + breathe_amount * br)
	art.rotation = deg_to_rad(sway_degrees * sin(_t * 0.6))
	var o := (orb_point - bottom_point).rotated(art.rotation) * art.scale
	# lửa: lớn dần rồi bập bùng, trôi nhẹ giữa hai bàn tay
	var t := maxf(_t - start_delay, 0.0)
	var grow := clampf(t / 1.0, 0.0, 1.0)
	grow = grow * grow * (3.0 - 2.0 * grow)
	var flick := 1.0 + 0.06 * sin(_t * 5.3) + 0.035 * sin(_t * 13.1)
	orb.position = o + Vector2(sin(_t * 1.1) * 3.0, sin(_t * 1.6) * 4.0)
	orb.scale = Vector2.ONE * grow * flick
	orb.modulate.a = grow
	# ánh lửa hắt lên người
	var lit := 0.75 + 0.12 * sin(_t * 9.0) + 0.08 * sin(_t * 3.7)
	art.modulate = Color(0.96, 0.94, 0.92).lerp(Color(1.06, 1.0, 0.94), grow * lit)
