class_name EarthMound
extends Node3D

## Cụm đất bị đội từ dưới lên, không có va chạm: rise() mặt đất nứt và phồng, burst() vỡ bung cho thứ bên dưới
## chui ra, sink() lún xuống rồi tự xóa.

## Các tảng đất. Gốc mỗi tảng nằm ở mép ngoài, +Z hướng ra ngoài, nên xoay quanh trục X là mép trong nhấc lên.
@export var chunks: Node3D
@export var soil: Node3D
@export var clods: GPUParticles3D
@export var radius := 1.6
## Độ sâu lúc nằm ẩn dưới mặt đất (mét): phải lớn hơn chiều cao lúc đã bung.
@export var hidden_depth := 1.8

func _ready() -> void:
	rotation.y = randf() * TAU
	position.y -= 0.15
	soil.position.y = -0.7

func rise(time: float) -> void:
	var tw := create_tween().set_parallel()
	tw.tween_property(self, "position:y", position.y + 0.15, time * 0.3)
	tw.tween_property(soil, "position:y", 0.0, time)
	for c: Node3D in chunks.get_children():
		var out := c.position.length() / radius           # 0: giữa cụm, 1: mép
		_move(c, c.position + Vector3.UP * lerpf(0.75, 0.05, out), randf_range(12.0, 24.0), time, Tween.TRANS_SINE)

func burst() -> void:
	clods.restart()
	for c: Node3D in chunks.get_children():
		var flat := Vector3(c.position.x, 0.0, c.position.z)
		var out := flat.length() / radius
		var pos := flat.normalized() * radius * lerpf(0.75, 1.08, out) + Vector3.UP * lerpf(0.35, 0.05, out)
		_move(c, pos, randf_range(28.0, 58.0), 0.25, Tween.TRANS_BACK)

func sink(time := 1.2) -> void:
	var tw := create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	tw.tween_property(self, "position:y", position.y - hidden_depth, time)
	tw.tween_callback(queue_free)

func _move(c: Node3D, pos: Vector3, tilt: float, time: float, trans: Tween.TransitionType) -> void:
	var tw := create_tween().set_parallel().set_trans(trans).set_ease(Tween.EASE_OUT)
	tw.tween_property(c, "position", pos, time)
	tw.tween_property(c, "rotation:x", deg_to_rad(tilt), time * randf_range(0.8, 1.0))
	tw.tween_property(c, "rotation:z", deg_to_rad(randf_range(-14.0, 14.0)), time)
