class_name TWFTouchButton
extends Control
## Nút tròn cho ngón tay. Không nhận chuột: TWFTouchControls chia từng ngón cho từng nút,
## nên bấm được nhiều nút cùng lúc (nút thường của Godot chỉ nhận một ngón).

signal touch_started
## offset: ngón đang lệch khỏi tâm nút bao xa (px khung thiết kế).
signal touch_dragged(offset: Vector2)
signal touch_ended

const RING := preload("res://assets/ui/Man_01_HUD/03_ThanhKyNang/SB_Orb_Frame.png")
const SEGMENTS := 48
const DISC_COLOR := Color("#15110E")
const EDGE_COLOR := Color("#0F0D0B")
const GOLD := Color("#B98A3A")

## Vẽ mặt nút (đĩa tối + vòng sắt). Tắt khi nút đã có hình riêng, vd. quả cầu nguyên tố.
@export var draw_face := true
## Viền vàng: chiêu tối thượng.
@export var gold_rim := false
## Vòng sắt to hơn mặt nút chừng này lần (phần thừa bị cắt theo mép tròn).
@export var ring_scale := 1.18
## Vùng chạm rộng hơn hình vẽ chừng này lần.
@export var hit_scale := 1.08
@export var pressed_scale := 0.94

var is_held := false
var _tween: Tween

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	pivot_offset = size * 0.5

func radius() -> float:
	return minf(size.x, size.y) * 0.5

## Điểm trên màn hình → lệch so với tâm nút, theo px khung thiết kế.
func to_offset(screen_pos: Vector2) -> Vector2:
	# Lấy tâm theo cha: nút đang co lại lúc bấm thì khoảng cách kéo vẫn đúng.
	var parent := get_parent() as CanvasItem
	return parent.get_global_transform_with_canvas().affine_inverse() * screen_pos - (position + size * 0.5)

func hit_test(screen_pos: Vector2) -> bool:
	return is_visible_in_tree() and to_offset(screen_pos).length() <= radius() * hit_scale

func press(screen_pos: Vector2) -> void:
	is_held = true
	_scale_to(pressed_scale)
	touch_started.emit()
	touch_dragged.emit(to_offset(screen_pos))

func drag(screen_pos: Vector2) -> void:
	touch_dragged.emit(to_offset(screen_pos))

func release() -> void:
	if not is_held:
		return
	is_held = false
	_scale_to(1.0)
	touch_ended.emit()

func _scale_to(k: float) -> void:
	if _tween and _tween.is_valid():
		_tween.kill()
	_tween = create_tween()
	_tween.tween_property(self, "scale", Vector2.ONE * k, 0.06)

func _draw() -> void:
	if not draw_face:
		return
	var c := size * 0.5
	var r := radius()
	draw_circle(c, r, DISC_COLOR, true, -1.0, true)
	_draw_content(c, r)
	_draw_disc_texture(RING, c, r, Vector2.ONE * ring_scale)
	if gold_rim:
		draw_arc(c, r + 3.0, 0.0, TAU, SEGMENTS, GOLD, 5.5, true)
	draw_arc(c, r + (7.5 if gold_rim else 2.0), 0.0, TAU, SEGMENTS, EDGE_COLOR, 4.0, true)

## Phần nằm giữa đĩa và vòng sắt; lớp con vẽ icon, hồi chiêu.
func _draw_content(_center: Vector2, _radius: float) -> void:
	pass

## Vẽ texture cắt theo hình tròn. cover = cỡ texture so với đường kính nút; on = lớp để vẽ lên (mặc định: chính nút).
func _draw_disc_texture(tex: Texture2D, center: Vector2, r: float, cover: Vector2, tint := Color.WHITE, on: CanvasItem = self) -> void:
	var pts := PackedVector2Array()
	var uvs := PackedVector2Array()
	for i in SEGMENTS:
		var d := Vector2.from_angle(TAU * i / SEGMENTS)
		pts.append(center + d * r)
		uvs.append(Vector2(0.5, 0.5) + d * 0.5 / cover)
	on.draw_colored_polygon(pts, tint, uvs, tex)
