## Thanh máu cơ bản trên đầu quái (không tên). Hiện khi bị đánh, tự ẩn sau 3 giây.
extends Control
class_name TWFEnemyHealthBar

@export var world_offset := Vector3(0, 2.0, 0)
@export var hide_after := 3.0
@onready var bar: TWFBar = $Bar
var target: Node3D
var _t := 0.0

func _ready() -> void:
	visible = false

func damage(cur: float, max_value: float) -> void:
	bar.set_value(cur, max_value)
	visible = true
	_t = hide_after

func _process(delta: float) -> void:
	if not visible: return
	if hide_after > 0.0:
		_t -= delta
		if _t <= 0.0: visible = false
	if target == null or not is_instance_valid(target): return
	var cam := get_viewport().get_camera_3d()
	if cam:
		var local := TWFUI.screen_to_local(get_parent() as CanvasItem, cam.unproject_position(target.global_position + world_offset))
		position = local - size * 0.5
