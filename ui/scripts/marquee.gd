## Khung cắt cho một Label: chữ dài quá khung thì cuộn ngang qua lại (marquee) thay vì cắt "…".
## Dùng: var m := TWFMarquee.wrap($Title)  → sau mỗi lần đổi chữ gọi m.refresh().
## Label vẫn là node cũ (chỉ đổi cha), nên các biến @onready trỏ tới nó vẫn dùng được.
extends Control
class_name TWFMarquee

## Tốc độ cuộn (px/giây).
@export var speed := 45.0
## Dừng ở mỗi đầu bao lâu (giây).
@export var pause := 1.2
## Tắt = đứng yên ở đầu chữ (phần thừa bị cắt gọn, không có "…").
var active := true: set = set_active

var label: Label
var _tween: Tween

## Bọc label trong một khung cắt cùng vị trí / kích thước.
static func wrap(l: Label, start_active := true) -> TWFMarquee:
	var m := TWFMarquee.new()
	m.name = String(l.name) + "Clip"
	m.clip_contents = true
	m.mouse_filter = Control.MOUSE_FILTER_IGNORE
	m.position = l.position
	m.size = l.size
	m.active = start_active
	var parent := l.get_parent()
	parent.add_child(m)
	parent.move_child(m, l.get_index())
	l.reparent(m, false)
	l.position = Vector2.ZERO
	l.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING
	l.clip_text = false
	l.autowrap_mode = TextServer.AUTOWRAP_OFF
	m.label = l
	m.resized.connect(m.refresh)
	m.refresh()
	return m

func set_active(v: bool) -> void:
	if active == v:
		return
	active = v
	refresh()

## Phần chữ thừa ra ngoài khung (px). 0 = vừa khung.
func overflow() -> float:
	if label == null:
		return 0.0
	return maxf(0.0, label.get_minimum_size().x - size.x)

func is_overflowing() -> bool:
	return overflow() > 1.0

## Gọi lại sau khi đổi chữ / đổi bề rộng khung.
func refresh() -> void:
	if label == null:
		return
	if _tween:
		_tween.kill()
		_tween = null
	label.position.x = 0.0
	var over := overflow()
	label.size = Vector2(size.x + over, size.y)
	if over <= 1.0 or not active:
		return
	var t := over / maxf(speed, 1.0)
	_tween = create_tween().set_loops()
	_tween.tween_interval(pause)
	_tween.tween_property(label, "position:x", -over, t).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_tween.tween_interval(pause)
	_tween.tween_property(label, "position:x", 0.0, t).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
