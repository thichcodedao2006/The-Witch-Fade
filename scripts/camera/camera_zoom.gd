class_name CameraZoom
extends Node

## Lùi / tiến camera gameplay bằng cách nhân follow_offset của PhantomCamera3D.
## Skill gọi: get_tree().get_first_node_in_group(CameraZoom.GROUP).zoom(1.22, 0.35)
## zoom(1.0, …) trả về khoảng cách gốc. Thời gian tính theo giây thật (không bị hitstop làm đứng).

const GROUP := &"camera_zoom"

## PlayerPCamera trong game_camera.tscn.
@export var pcam: PhantomCamera3D

var _base := Vector3.ZERO
var _tween: Tween

func _ready() -> void:
	add_to_group(GROUP)
	if pcam:
		_base = pcam.follow_offset
	else:
		push_warning("CameraZoom: chưa gán pcam")

## factor > 1: lùi ra xa. 1: về như cũ.
func zoom(factor: float, duration := 0.3) -> void:
	if pcam == null:
		return
	if _tween and _tween.is_valid():
		_tween.kill()
	_tween = create_tween().set_ignore_time_scale(true)
	_tween.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_tween.tween_property(pcam, "follow_offset", _base * factor, maxf(duration, 0.01))
