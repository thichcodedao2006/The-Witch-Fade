# res://core/orient.gd
class_name Orient
extends RefCounted

## Hàm xoay dùng chung cho mọi thực thể skill (đạn, roi, vệt…).
## Quy ước: hướng "tới" của thực thể là trục +X (dựng như đang bay / vươn sang PHẢI).
## Gọi trực tiếp: Orient.face_ground(...), Orient.face_screen(...).

## Xoay node quanh trục Y cho +X chỉ theo dir trên mặt đất.
## Dùng cho phần VA CHẠM (Pivot, hoặc node gốc của đạn).
static func face_ground(node: Node3D, dir: Vector3) -> void:
	var x := Vector3(dir.x, 0.0, dir.z)
	if x.length() < 0.001:
		return
	x = x.normalized()
	var keep_scale := node.scale
	node.global_basis = Basis(x, Vector3.UP, x.cross(Vector3.UP))
	node.scale = keep_scale

## Đặt node phẳng với màn hình, xoay trong mặt phẳng màn hình cho +X chỉ theo dir.
## Dùng cho phần HÌNH ẢNH (Visual).
## origin: vị trí thật của thực thể. toward_camera: đẩy hình về phía camera (mét).
## keep_upright: lật dọc khi hướng sang trái để hình không lộn ngược.
static func face_screen(visual: Node3D, origin: Vector3, dir: Vector3,
		toward_camera := 0.0, keep_upright := true, base_scale := Vector3.ONE) -> void:
	var cam := visual.get_viewport().get_camera_3d()
	if cam == null or dir.length() < 0.001:
		return
	var a := cam.unproject_position(origin)
	var b := cam.unproject_position(origin + dir.normalized())
	var d := b - a
	if d.length() < 0.001:
		return
	var angle := atan2(-d.y, d.x)
	var basis := cam.global_basis.orthonormalized() * Basis(Vector3.BACK, angle)
	if keep_upright and cos(angle) < 0.0:
		basis = basis * Basis.from_scale(Vector3(1.0, -1.0, 1.0))
	visual.global_basis = basis * Basis.from_scale(base_scale)
	var to_cam := (cam.global_position - origin).normalized()
	visual.global_position = origin + to_cam * toward_camera
	
## Hình nằm DỌC THEO MẶT ĐẤT: trục +X = dir trên mặt phẳng ngang, mặt hình lật về phía camera.
## Dùng cho hình dài bám theo đường đánh trên đất (roi, dây, tia…): chiều dài co theo phối cảnh
## giống hệt vùng va chạm, không cắm xuống đất khi đánh về phía camera.
## Hình ngắn (đạn) thì dùng face_screen.
static func face_along_ground(visual: Node3D, origin: Vector3, dir: Vector3,
		toward_camera := 0.0, keep_upright := true, base_scale := Vector3.ONE) -> void:
	var cam := visual.get_viewport().get_camera_3d()
	var x := Vector3(dir.x, 0.0, dir.z)
	if cam == null or x.length() < 0.001:
		return
	x = x.normalized()
	var to_cam := (cam.global_position - origin).normalized()
	var z := (to_cam - x * to_cam.dot(x)).normalized()    # mặt hình: hướng về camera, vuông góc với dây
	var y := z.cross(x)
	var basis := Basis(x, y, z)
	if keep_upright and y.y < 0.0:
		basis = basis * Basis.from_scale(Vector3(1.0, -1.0, 1.0))
	visual.global_basis = basis * Basis.from_scale(base_scale)
	visual.global_position = origin + to_cam * toward_camera
