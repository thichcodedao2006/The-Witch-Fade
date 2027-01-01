## Nút Sổ phù thủy ở góc dưới-phải HUD kèm badge phím [I].
## Cho phép click chuột hoặc bấm phím I để mở sách; cung cấp vị trí neo để WitchBook
## chạy animation bay từ góc màn hình ra giữa khi mở và bay ngược về khi đóng.
extends Control
class_name TWFHudBookButton

signal pressed

@onready var book_icon: TextureRect = $BookIcon
@onready var key_badge: Control = $KeyBadge
@onready var key_label: Label = $KeyBadge/Label
@onready var new_badge: Control = $NewBadge
## Chấm đỏ: còn điểm kỹ năng chưa dùng. Là con của BookIcon nên tự ẩn / phóng theo sách.
@onready var point_dot: Control = $BookIcon/PointDot

var _hover_tween: Tween
var _new_tween: Tween
var _dock_hidden := false
var _has_new := false

func _ready() -> void:
	mouse_entered.connect(_on_hover.bind(true))
	mouse_exited.connect(_on_hover.bind(false))
	book_icon.pivot_offset = book_icon.size * 0.5
	refresh_key_label()
	TWFSettings.add_keybind_listener(refresh_key_label)

func refresh_key_label() -> void:
	if not is_node_ready() or key_label == null:
		return
	key_badge.visible = not _dock_hidden and not TWFTouch.is_active()
	var k := TWFSkillSlot.key_label(&"open_book")
	key_label.text = k if k != "" else "Tab"

func _gui_input(e: InputEvent) -> void:
	var mb := e as InputEventMouseButton
	if mb and mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
		pressed.emit()
		accept_event()

func _on_hover(on: bool) -> void:
	if _dock_hidden:
		return
	if _hover_tween and is_instance_valid(_hover_tween):
		_hover_tween.kill()
	_hover_tween = create_tween().set_parallel(true).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_hover_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	_hover_tween.tween_property(book_icon, "scale", Vector2.ONE * (1.08 if on else 1.0), 0.16)
	_hover_tween.tween_property(book_icon, "position:y", -6.0 if on else 0.0, 0.16)

## Ẩn tạm cuốn sách ở góc HUD trong lúc sách đang bay / mở ở giữa màn hình.
func set_docked_visible(v: bool) -> void:
	_dock_hidden = not v
	book_icon.visible = v
	key_badge.visible = v and not TWFTouch.is_active()
	_refresh_new_badge()
	if v:
		book_icon.scale = Vector2.ONE
		book_icon.position = Vector2.ZERO

## Bật / tắt chấm đỏ báo còn điểm kỹ năng chưa dùng.
func set_has_points(on: bool) -> void:
	point_dot.visible = on

## Bật / tắt badge NEW nhấp nháy trên cuốn sách góc HUD.
func set_has_new(on: bool) -> void:
	_has_new = on
	if is_node_ready():
		_refresh_new_badge()

func _refresh_new_badge() -> void:
	if _new_tween and is_instance_valid(_new_tween):
		_new_tween.kill()
		_new_tween = null
	var show_badge := _has_new and not _dock_hidden
	new_badge.visible = show_badge
	new_badge.modulate.a = 1.0
	new_badge.scale = Vector2.ONE
	if not show_badge or not is_inside_tree():
		return
	new_badge.pivot_offset = new_badge.size * 0.5
	_new_tween = create_tween().set_loops()
	_new_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	_new_tween.tween_property(new_badge, "modulate:a", 0.45, 0.55).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_new_tween.parallel().tween_property(new_badge, "scale", Vector2(1.09, 1.09), 0.55).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_new_tween.tween_property(new_badge, "modulate:a", 1.0, 0.55).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_new_tween.parallel().tween_property(new_badge, "scale", Vector2.ONE, 0.55).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)

## Trả về vùng Rect2 của icon cuốn sách trong hệ tọa độ 1920×1080 của HUD/Root.
func get_icon_design_rect(target_space: Control) -> Rect2:
	var gx := book_icon.get_global_rect()
	var inv := target_space.get_global_transform().affine_inverse()
	var tl: Vector2 = inv * gx.position
	var br: Vector2 = inv * gx.end
	return Rect2(tl, br - tl)
