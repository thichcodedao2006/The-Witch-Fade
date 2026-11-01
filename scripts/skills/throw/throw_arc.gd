# res://skills/core/throw_arc.gd
class_name ThrowArc
extends Node3D

## Vật bay vòng cung từ điểm ném tới điểm đích, rơi đúng điểm đích (không dùng vật lý).
## Cách dùng: instantiate → thêm vào thế giới → launch(from, to) → await landed.
## Không phụ thuộc skill nào; dùng chung cho mọi vật được ném (hạt gai, bom, bình thuốc…).

## Phát khi chạm điểm đích.
signal landed(pos: Vector3)

@export_group("Đường bay")
## Tốc độ theo phương ngang (m/s). Thời gian bay = khoảng cách ÷ tốc độ, kẹp trong [min, max].
@export var speed := 14.0
@export var min_flight_time := 0.25
@export var max_flight_time := 0.6
## Độ cao đỉnh vòng cung (mét).
@export var arc_height := 1.8

@export_group("Node trong scene")
## Hình vật bay (billboard).
@export var body: Node3D
## Bóng dưới đất (nằm phẳng). Tùy chọn.
@export var shadow: Node3D
## Hiệu ứng khi chạm đất. Tùy chọn.
@export var land_effect: PackedScene

var _from := Vector3.ZERO
var _to := Vector3.ZERO
var _time := 0.1
var _elapsed := 0.0
var _flying := false
var _shadow_scale := Vector3.ONE

## Bắt đầu bay từ from tới to. Gọi SAU khi đã thêm vào thế giới.
func launch(from: Vector3, to: Vector3) -> void:
	_from = from
	_to = to
	var flat := Vector2(to.x - from.x, to.z - from.z).length()
	_time = clampf(flat / speed, min_flight_time, max_flight_time)
	_elapsed = 0.0
	if shadow:
		_shadow_scale = shadow.scale
	_flying = true
	_update(0.0)

func _physics_process(delta: float) -> void:
	if not _flying:
		return
	_elapsed += delta
	var t := minf(_elapsed / _time, 1.0)
	_update(t)
	if t >= 1.0:
		_land()

## Phần ngang đi thẳng từ from tới to.
## Phần cao cộng thêm parabol 4·t·(1−t): bằng 0 ở hai đầu, đạt arc_height ở giữa.
func _update(t: float) -> void:
	var flat_pos := _from.lerp(_to, t)
	var height := arc_height * 4.0 * t * (1.0 - t)
	global_position = flat_pos
	if body:
		body.global_position = flat_pos + Vector3.UP * height
	if shadow:
		shadow.global_position = Vector3(flat_pos.x, _to.y + 0.02, flat_pos.z)
		shadow.scale = _shadow_scale * lerpf(1.0, 0.5, height / maxf(arc_height, 0.01))

func _land() -> void:
	_flying = false
	if land_effect:
		var fx: Node3D = land_effect.instantiate()
		get_parent().add_child(fx)
		fx.global_position = _to
	landed.emit(_to)
	queue_free()
