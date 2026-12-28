class_name EmberStream
extends MultiMeshInstance3D

## Nhiều đốm lửa có đuôi bay về một điểm, vẽ bằng MỘT MultiMesh (một lần vẽ cho tất cả):
##  - fly_to(): bay vòng cung từ quái về cầu lửa (cộng hưởng của Viêm Đế).
##  - swirl_in(): xoáy vào tâm (Lốc Lửa kéo quái).
## Chỉ là hình ảnh. Bay hết thì tự xóa.

## Một đốm vừa tới nơi.
signal arrived

const TRAIL := 6
const PIXEL := 0.03125
const COLORS: Array[Color] = [Color("#fff6ce"), Color("#ffda60"), Color("#faa02c"), Color("#ec621c"),
	Color("#be2c16"), Color("#7a1812")]

var _from: PackedVector3Array = []
var _bend: PackedVector3Array = []
var _time: PackedFloat32Array = []        # < 0: còn chờ
var _life: PackedFloat32Array = []
var _target: Node3D
var _center := Vector3.ZERO
var _swirl := 0.0                         # 0 = bay vòng cung
var _size := PIXEL
var _step := 0.045                        # khoảng cách giữa hai đốt đuôi (tỉ lệ quãng bay)

func _ready() -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = QuadMesh.new()
	mm.instance_count = 1                 # một ô mẫu để ShaderPrewarm có cái mà vẽ
	mm.set_instance_transform(0, Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * 0.1), Vector3.ZERO))
	mm.set_instance_color(0, COLORS[0])
	multimesh = mm
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	custom_aabb = AABB(Vector3.ONE * -20.0, Vector3.ONE * 40.0)
	set_process(false)

## Mỗi điểm trong from là một đốm; tới nơi thì phát arrived.
func fly_to(target: Node3D, from: PackedVector3Array, max_delay := 0.55) -> void:
	_target = target
	_size = 5.0 * PIXEL
	for p in from:
		_add(p, Vector3(randf_range(-1.5, 1.5), randf_range(1.5, 4.0), 0.0), randf_range(0.0, max_delay),
			randf_range(0.42, 0.6))
	_begin()

## count đốm rải quanh center, xoáy vào tâm trong khoảng time giây.
func swirl_in(center: Vector3, radius: float, time: float, count := 46) -> void:
	_center = center + Vector3.UP * 0.2
	_swirl = 1.5
	_step = 0.05
	_size = 3.0 * PIXEL
	for i in count:
		var a := randf() * TAU
		var r := randf_range(0.5, 1.05) * radius
		_add(center + Vector3(cos(a) * r, randf_range(0.2, 1.3), sin(a) * r), Vector3.ZERO,
			randf_range(0.0, time * 0.4), randf_range(time * 0.64, time))
	_begin()

func _add(from: Vector3, bend: Vector3, delay: float, life: float) -> void:
	_from.append(from)
	_bend.append(bend)
	_time.append(-delay)
	_life.append(life)

func _begin() -> void:
	if _from.is_empty():
		queue_free()
		return
	# custom_aabb tính quanh node: phải đặt node tại chỗ diễn, để ở gốc bản đồ thì đánh ở xa sẽ bị cắt, không vẽ
	global_position = _center if _swirl != 0.0 else _target.global_position
	multimesh.instance_count = _from.size() * TRAIL
	multimesh.visible_instance_count = 0
	set_process(true)

func _process(delta: float) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null or (_swirl == 0.0 and not is_instance_valid(_target)):
		queue_free()
		return
	var face := cam.global_basis.orthonormalized()
	var to_local := global_transform.affine_inverse()
	var goal := _center if _swirl != 0.0 else _target.global_position
	var shown := 0
	var alive := false
	for i in _from.size():
		var t := _time[i]
		if t >= _life[i]:
			continue
		t += delta
		_time[i] = t
		if t >= _life[i]:
			arrived.emit()
			continue
		alive = true
		if t < 0.0:
			continue
		for j in range(TRAIL - 1, -1, -1):        # đuôi trước, đầu sau: đầu nằm trên
			var k := clampf(t / _life[i] - j * _step, 0.0, 1.0)
			var b := face.scaled(Vector3.ONE * _size * (1.0 - 0.45 * j / TRAIL))
			multimesh.set_instance_transform(shown, to_local * Transform3D(b, _point(i, goal, k)))
			multimesh.set_instance_color(shown, COLORS[j])
			shown += 1
	multimesh.visible_instance_count = shown
	if not alive:
		queue_free()

func _point(i: int, goal: Vector3, k: float) -> Vector3:
	var from := _from[i]
	if _swirl != 0.0:
		var e := pow(k, 1.6)
		return goal + (from - goal).rotated(Vector3.UP, e * _swirl) * (1.0 - e)
	var m := pow(k, 1.5)
	var mid := (from + goal) * 0.5 + _bend[i]
	mid.y = maxf(from.y, goal.y) + _bend[i].y
	return from.lerp(mid, m).lerp(mid.lerp(goal, m), m)
