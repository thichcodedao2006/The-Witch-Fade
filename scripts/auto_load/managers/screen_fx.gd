# res://core/screen_fx.gd  → Autoload "ScreenFX"
extends Node

## Hiệu ứng toàn màn hình: dừng hình (hitstop), làm tối thế giới (ulti, cutscene), chớp sáng.
## Mọi thời gian ở đây tính theo GIÂY THẬT, không bị ảnh hưởng khi game đang dừng hình.

## Nhóm chứa đèn chính của map (DirectionalLight3D). Đèn trong nhóm này bị giảm sáng khi tối.
const SUN_GROUP := &"sun"

var _light_energy: Dictionary = {}     # đèn -> cường độ gốc
var _ambient := -1.0
var _dim := 0.0     
var _freeze_until := 0.0
var _freezing := false  
var _flash_rect: ColorRect
var _flash_tween: Tween

# Rung màn hình kiểu "trauma" của bàn thử VFX Ong chúa (đơn vị px trên màn 800×450 của artifact).
const SHAKE_REF_H := 450.0
const SHAKE_MAX_PX := 24.0
const SHAKE_MAX_ROLL := 0.045
## shortcut: khoảng cách camera → mặt đất cố định (CameraRig và GameCamera đều ~42,4 m); đổi offset camera thì sửa.
const SHAKE_CAM_DIST := 42.4
var _trauma := 0.0
var _rumble := 0.0
var _rumble_until := 0.0
var _kick := Vector2.ZERO               # px màn hình: x sang phải, y xuống dưới
var _last_real := 0.0
var _cam: Camera3D
var _cam_written := Transform3D.IDENTITY
var _cam_delta := Transform3D.IDENTITY

func _ready() -> void:
	process_priority = 1000             # chạy sau camera rig / PhantomCameraHost (300)
	_set_dim(0.0)
	_make_flash_layer()

## Rung 1 phát (artifact shake(a)): 3 nhẹ · 6 vừa · 11 mạnh · 16 cực đại. Cộng dồn, tắt dần 1,25/s.
func shake(amount: float) -> void:
	if not TWFSettings.shake_enabled():
		return
	_trauma = minf(1.0, maxf(_trauma, amount / 10.0) + amount / 60.0)

## Rung đều tối thiểu amount trong seconds giây thật (gọi mỗi frame để rung liên tục).
func rumble(amount: float, seconds := 0.09) -> void:
	if not TWFSettings.shake_enabled():
		return
	_rumble = maxf(_rumble, amount / 10.0)
	_rumble_until = maxf(_rumble_until, _real() + seconds)

## Giật màn theo hướng (px màn hình, Vector2.DOWN = giật xuống), hồi nhanh.
func kick(dir: Vector2, px: float) -> void:
	if not TWFSettings.shake_enabled():
		return
	_kick += dir * px

func _process(_delta: float) -> void:
	var now := _real()
	var dt := minf(now - _last_real, 0.05)
	_last_real = now
	_trauma = maxf(0.0, _trauma - dt * 1.25)
	if now > _rumble_until:
		_rumble = 0.0
	_kick *= pow(0.0004, dt)
	_apply_shake()

## Gỡ độ lệch frame trước (nếu camera chưa bị ai ghi đè) rồi đặt độ lệch mới, theo trục của camera.
func _apply_shake() -> void:
	var cam := get_viewport().get_camera_3d()
	if cam != _cam:
		_cam = cam
		_cam_delta = Transform3D.IDENTITY
	if cam == null:
		return
	var tr := cam.transform
	var basis := tr.basis
	if tr.basis.is_equal_approx(_cam_written.basis):
		basis = tr.basis * _cam_delta.basis.inverse()
	var origin := tr.origin
	if tr.origin.is_equal_approx(_cam_written.origin):
		origin = tr.origin - basis * _cam_delta.origin
	var t := maxf(_trauma, _rumble)
	t *= t
	if t < 0.0001 and _kick.length() < 0.05:
		_cam_delta = Transform3D.IDENTITY
	else:
		var m_per_px := 2.0 * SHAKE_CAM_DIST * tan(deg_to_rad(cam.fov) * 0.5) / SHAKE_REF_H
		var px := Vector2(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0)) * SHAKE_MAX_PX * t + _kick
		_cam_delta = Transform3D(Basis(Vector3.BACK, SHAKE_MAX_ROLL * t * randf_range(-1.0, 1.0)),
			Vector3(px.x, -px.y, 0.0) * m_per_px)
	cam.transform = Transform3D(basis, origin) * _cam_delta
	_cam_written = cam.transform

func _real() -> float:
	return Time.get_ticks_usec() / 1000000.0

## Dừng hình trong seconds giây thật. Gọi chồng nhau thì gộp lại: dừng tới mốc muộn nhất,
## không bị lần gọi trước trả tốc độ về sớm.
func hitstop(seconds: float) -> void:
	var now := Time.get_ticks_msec() / 1000.0
	_freeze_until = maxf(_freeze_until, now + seconds)
	if _freezing:
		return                                   # đang dừng: chỉ kéo dài mốc kết thúc
	_freezing = true
	Engine.time_scale = 0.0
	while Time.get_ticks_msec() / 1000.0 < _freeze_until:
		await get_tree().process_frame           # vẫn phát mỗi frame dù time_scale = 0
	Engine.time_scale = 1.0
	_freezing = false

## Làm tối thế giới tới amount (0 → 1) trong fade giây thật.
func dim_world(amount: float, fade := 0.2) -> void:
	var tw := create_tween().set_ignore_time_scale(true).set_parallel(true)
	tw.tween_method(_set_dim, _get_dim(), amount, fade)
	for light in get_tree().get_nodes_in_group(SUN_GROUP):
		if not _light_energy.has(light):
			_light_energy[light] = light.light_energy
		tw.tween_property(light, "light_energy", _light_energy[light] * (1.0 - amount), fade)
	var env := _environment()
	if env:
		if _ambient < 0.0:
			_ambient = env.ambient_light_energy
		tw.tween_property(env, "ambient_light_energy", _ambient * (1.0 - amount), fade)
	await tw.finished

## Trả thế giới về độ sáng bình thường.
func undim(fade := 0.2) -> void:
	var tw := create_tween().set_ignore_time_scale(true).set_parallel(true)
	tw.tween_method(_set_dim, _get_dim(), 0.0, fade)
	for light in _light_energy:
		if is_instance_valid(light):
			tw.tween_property(light, "light_energy", _light_energy[light], fade)
	var env := _environment()
	if env and _ambient >= 0.0:
		tw.tween_property(env, "ambient_light_energy", _ambient, fade)
	await tw.finished
	_light_energy.clear()
	_ambient = -1.0

## Chớp sáng toàn màn hình (vụ nổ lớn): hiện ngay ở độ đậm strength rồi mờ dần trong fade giây thật.
func flash(strength := 0.9, fade := 0.35, color := Color(1.0, 0.97, 0.88)) -> void:
	if _flash_rect == null or not TWFSettings.flash_enabled():
		return
	if _flash_tween and _flash_tween.is_valid():
		_flash_tween.kill()
	color.a = clampf(strength, 0.0, 1.0)
	_flash_rect.color = color
	_flash_tween = create_tween().set_ignore_time_scale(true)
	_flash_tween.tween_property(_flash_rect, "color:a", 0.0, maxf(fade, 0.01))

func _make_flash_layer() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 100                            # trên HUD và hộp thoại
	add_child(layer)
	_flash_rect = ColorRect.new()
	_flash_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_flash_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_flash_rect.color = Color(1, 1, 1, 0)
	layer.add_child(_flash_rect)

## Chờ seconds giây thật (vẫn chạy khi time_scale = 0).
func wait_real(seconds: float) -> void:
	await get_tree().create_timer(seconds, true, false, true).timeout

func _set_dim(v: float) -> void:
	_dim = v
	RenderingServer.global_shader_parameter_set(&"world_dim", v)

func _get_dim() -> float:
	return _dim

func _environment() -> Environment:
	var world := get_viewport().find_world_3d()
	return world.environment if world else null
