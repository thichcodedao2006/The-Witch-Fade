class_name CinematicCamera
extends Node

## Góc máy điện ảnh cho các cutscene viết bằng code (nghi lễ ở Miếu, Mộc Hươu thành hình trên đỉnh núi).
## Bọc một PhantomCamera3D tạm thời: begin() chiếm quyền camera qua CutsceneDirector (lia mượt từ camera
## gameplay), sau đó cut / move_to / arc_to / zoom_to điều khiển trực tiếp vị trí + điểm nhìn,
## end() trả camera về người chơi rồi tự hủy.
## Rung màn hình của ScreenFX vẫn cộng đè lên camera như bình thường.
##
## Dự án bật physics interpolation nên PhantomCameraHost chép góc máy sang Camera3D ở _physics_process.
## Mọi chuyển động máy ở đây (tween, bám theo) vì thế cũng chạy theo nhịp physics: nếu chạy theo khung
## hình (idle), host lấy mẫu lệch nhịp → máy giật rõ ở các cú lia nhanh.
## Nhân vật là sprite billboard vẽ cho góc nhìn gameplay (phía +Z): muốn hình nhân vật tự nhiên thì
## dùng pan_to / pan_follow (máy đứng yên, chỉ xoay) thay vì đưa máy vòng ra sau lưng nhân vật.
##
## Dùng:
##   var cam := CinematicCamera.create(self, 30.0)
##   await cam.begin(pos, look, 0.9)
##   await cam.move_to(pos2, look2, 2.0)
##   await cam.end()

signal shot_finished

## process_physics_priority của PhantomCameraHost trong game_camera.tscn.
const HOST_PHYSICS_PRIORITY := 300

## FOV mặc định của góc máy (camera gameplay dùng 25°).
@export_range(5.0, 90.0, 0.5) var fov := 30.0

var pcam: PhantomCamera3D
var _pos := Vector3.ZERO
var _look := Vector3.FORWARD
var _move_tw: Tween
var _fov_tw: Tween
var _active := false
var _track: Node3D
var _track_offset := Vector3.ZERO
var _track_look := Vector3.ZERO
var _track_smooth := 3.0
## true: máy đứng yên, chỉ điểm nhìn bám theo _track (pan_follow).
var _track_pan_only := false
## Vừa cắt cảnh: chờ host chép góc máy mới sang Camera3D rồi xóa nội suy (không lướt qua khung trung gian).
var _snap_pending := false


## Ẩn / hiện HUD gameplay (máu, ô skill…) của TWFHud trong scene hiện tại.
## CutsceneDirector.hide_hud() chỉ đếm người yêu cầu, phần ẩn thật do TWFHud làm (bảng nhiệm vụ TWFHud
## tự ẩn theo CutsceneDirector.hide_hud(), không qua hàm này).
static func set_gameplay_hud_hidden(from: Node, hidden: bool, duration := 0.4) -> void:
	var scene := from.get_tree().current_scene if from != null and from.is_inside_tree() else null
	if scene == null:
		return
	for n in scene.find_children("*", "CanvasLayer", true, false):
		if n is TWFHud:
			(n as TWFHud).set_gameplay_hud_hidden(hidden, duration)
			return


## Tạo góc máy gắn vào owner_node (bị hủy cùng owner_node nếu cảnh bị ngắt giữa chừng).
static func create(owner_node: Node, fov_deg := 30.0) -> CinematicCamera:
	var c := CinematicCamera.new()
	c.name = "CinematicCamera"
	c.fov = fov_deg
	owner_node.add_child(c)
	return c


func _ready() -> void:
	# Sau PhantomCameraHost (process_physics_priority = 300): lúc xóa nội suy sau cú cắt, host đã chép
	# góc máy mới trong cùng nhịp physics.
	process_physics_priority = HOST_PHYSICS_PRIORITY + 10
	pcam = PhantomCamera3D.new()
	pcam.name = "CinematicPCam"
	pcam.top_level = true
	var cam_res := Camera3DResource.new()
	cam_res.fov = fov
	cam_res.near = 0.3
	cam_res.far = 400.0
	pcam.camera_3d_resource = cam_res
	var tw_res := PhantomCameraTween.new()
	tw_res.duration = 0.9
	tw_res.transition = PhantomCameraTween.TransitionType.SINE
	tw_res.ease = PhantomCameraTween.EaseType.EASE_IN_OUT
	pcam.tween_resource = tw_res
	var scene := get_tree().current_scene
	(scene if scene else get_parent()).add_child(pcam)


func _exit_tree() -> void:
	_kill_tweens()
	if _active:
		_active = false
		CutsceneDirector.release_camera()
	if is_instance_valid(pcam):
		pcam.queue_free()


## Đặt góc máy rồi lia từ camera hiện tại sang trong blend giây (chờ lia xong).
func begin(pos: Vector3, look: Vector3, blend := 0.9) -> void:
	_apply(pos, look)
	if pcam.tween_resource:
		pcam.tween_resource.duration = maxf(blend, 0.01)
	_active = true
	await CutsceneDirector.focus_camera(pcam)


## Trả camera về camera bám người chơi (lia theo tween của camera đó), chờ xong rồi tự hủy.
func end() -> void:
	_kill_tweens()
	if _active:
		_active = false
		await CutsceneDirector.release_camera()
	queue_free()


## Cắt cảnh: nhảy ngay tới góc máy mới (không lia).
func cut(pos: Vector3, look: Vector3, new_fov := -1.0) -> void:
	_kill_tweens()
	_track = null
	_apply(pos, look)
	if new_fov > 0.0:
		_set_fov(new_fov)
	_snap_pending = true


## Dolly / crane thẳng: nội suy riêng vị trí và điểm nhìn (không xoay giật như nội suy basis).
func move_to(pos: Vector3, look: Vector3, duration: float,
		trans := Tween.TRANS_SINE, ease := Tween.EASE_IN_OUT) -> void:
	var from_pos := _pos
	var from_look := _look
	await _run(func(t: float) -> void:
		_apply(from_pos.lerp(pos, t), from_look.lerp(look, t)),
		duration, trans, ease)


## Lia vòng cung quanh pivot (xoay ngang): vị trí nội suy theo góc + bán kính + độ cao quanh pivot,
## điểm nhìn trượt dần sang look. Dùng cho cú "xoay camera sang hướng đỉnh núi" / "quay lại phía sau".
func arc_to(pivot: Vector3, pos: Vector3, look: Vector3, duration: float,
		trans := Tween.TRANS_SINE, ease := Tween.EASE_IN_OUT) -> void:
	var a := _pos - pivot
	var b := pos - pivot
	var ang_a := atan2(a.z, a.x)
	var ang_b := atan2(b.z, b.x)
	var d_ang := wrapf(ang_b - ang_a, -PI, PI)
	var r_a := Vector2(a.x, a.z).length()
	var r_b := Vector2(b.x, b.z).length()
	var from_look := _look
	await _run(func(t: float) -> void:
		var ang := ang_a + d_ang * t
		var r := lerpf(r_a, r_b, t)
		var h := lerpf(a.y, b.y, t)
		_apply(pivot + Vector3(cos(ang) * r, h, sin(ang) * r), from_look.lerp(look, t)),
		duration, trans, ease)


## Quỹ đạo quanh center từ góc from_deg tới to_deg (độ, đo từ trục +X theo chiều +Z), nhìn vào center + look_offset.
func orbit(center: Vector3, radius: float, height: float, from_deg: float, to_deg: float,
		duration: float, look_offset := Vector3.ZERO, trans := Tween.TRANS_SINE, ease := Tween.EASE_IN_OUT) -> void:
	await _run(func(t: float) -> void:
		var ang := deg_to_rad(lerpf(from_deg, to_deg, t))
		_apply(center + Vector3(cos(ang) * radius, height, sin(ang) * radius), center + look_offset),
		duration, trans, ease)


## Đổi tiêu cự (zoom quang học) trong duration giây, không chờ.
func zoom_to(new_fov: float, duration: float, trans := Tween.TRANS_SINE, ease := Tween.EASE_IN_OUT) -> void:
	if _fov_tw and _fov_tw.is_valid():
		_fov_tw.kill()
	if duration <= 0.0:
		_set_fov(new_fov)
		return
	_fov_tw = _physics_tween().set_trans(trans).set_ease(ease)
	_fov_tw.tween_method(_set_fov, pcam.fov, new_fov, duration)


## Xoay máy tại chỗ (pan / tilt) sang nhìn look: vị trí giữ nguyên, hướng nhìn nội suy theo góc
## (đều hơn nội suy điểm nhìn khi hai điểm cách máy khác xa nhau).
func pan_to(look: Vector3, duration: float,
		trans := Tween.TRANS_SINE, ease := Tween.EASE_IN_OUT) -> void:
	var pos := _pos
	var from_dir := _look - pos
	var to_dir := look - pos
	if from_dir.length_squared() < 0.0001 or to_dir.length_squared() < 0.0001:
		await move_to(pos, look, duration, trans, ease)
		return
	var from_len := from_dir.length()
	var to_len := to_dir.length()
	var a := from_dir / from_len
	var b := to_dir / to_len
	await _run(func(t: float) -> void:
		_apply(pos, pos + a.slerp(b, t) * lerpf(from_len, to_len, t)),
		duration, trans, ease)


## Máy đứng yên, chỉ xoay theo target (điểm nhìn = target + look_offset, có độ trễ mượt).
## Dừng khi gọi cut / move_to / pan_to / arc_to / orbit / track / stop_tracking. Không chờ.
func pan_follow(target: Node3D, look_offset := Vector3.ZERO, smooth := 3.0) -> void:
	if _move_tw and _move_tw.is_valid():
		_move_tw.kill()
	_track = target
	_track_pan_only = true
	_track_offset = look_offset
	_track_smooth = maxf(smooth, 0.1)


## Máy bám theo target (camera = target + offset, có độ trễ mượt), điểm nhìn trượt dần về look.
## Dừng khi gọi cut / move_to / arc_to / orbit / stop_tracking. Không chờ.
func track(target: Node3D, offset: Vector3, look: Vector3, smooth := 3.0) -> void:
	if _move_tw and _move_tw.is_valid():
		_move_tw.kill()
	_track = target
	_track_pan_only = false
	_track_offset = offset
	_track_look = look
	_track_smooth = maxf(smooth, 0.1)


func stop_tracking() -> void:
	_track = null


func _physics_process(delta: float) -> void:
	if _snap_pending:
		_snap_pending = false
		var cam := get_viewport().get_camera_3d()
		if cam != null:
			cam.reset_physics_interpolation()
	if _track == null:
		return
	if not is_instance_valid(_track) or not _track.is_inside_tree():
		_track = null
		return
	var k := 1.0 - exp(-_track_smooth * delta)
	if _track_pan_only:
		_apply(_pos, _look.lerp(_track.global_position + _track_offset, k))
	else:
		_apply(_pos.lerp(_track.global_position + _track_offset, k), _look.lerp(_track_look, k))


func get_position() -> Vector3:
	return _pos


func get_look() -> Vector3:
	return _look


func _run(step: Callable, duration: float, trans: Tween.TransitionType, ease: Tween.EaseType) -> void:
	_track = null
	if _move_tw and _move_tw.is_valid():
		_move_tw.kill()
	if duration <= 0.0:
		step.call(1.0)
		return
	_move_tw = _physics_tween().set_trans(trans).set_ease(ease)
	_move_tw.tween_method(step, 0.0, 1.0, duration)
	await _move_tw.finished
	shot_finished.emit()


## Tween chạy theo nhịp physics, cùng nhịp với PhantomCameraHost (xem ghi chú đầu file).
func _physics_tween() -> Tween:
	return create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)


func _apply(pos: Vector3, look: Vector3) -> void:
	_pos = pos
	_look = look
	if not is_instance_valid(pcam) or not pcam.is_inside_tree():
		return
	var dir := look - pos
	if dir.length_squared() < 0.0001:
		return
	var up := Vector3.UP if absf(dir.normalized().y) < 0.98 else Vector3.BACK
	pcam.look_at_from_position(pos, look, up)


func _set_fov(v: float) -> void:
	if is_instance_valid(pcam) and pcam.camera_3d_resource:
		pcam.fov = v


func _kill_tweens() -> void:
	if _move_tw and _move_tw.is_valid():
		_move_tw.kill()
	if _fov_tw and _fov_tw.is_valid():
		_fov_tw.kill()
