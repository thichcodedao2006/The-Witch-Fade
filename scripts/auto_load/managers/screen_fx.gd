# res://core/screen_fx.gd  → Autoload "ScreenFX"
extends Node

## Hiệu ứng toàn màn hình: dừng hình (hitstop), làm tối thế giới (ulti, cutscene), chớp sáng.
## Mọi thời gian ở đây tính theo GIÂY THẬT, không bị ảnh hưởng khi game đang dừng hình.

## Nhóm chứa đèn chính của map (DirectionalLight3D). Đèn trong nhóm này bị giảm sáng khi tối.
const SUN_GROUP := &"sun"

var _light_energy: Dictionary = {}     # đèn -> cường độ gốc
var _ambient := -1.0
var _dim := 0.0     
## Mức tối nền giữ lâu (vd. trời tối dần theo giai đoạn boss): undim() trả về mức này thay vì sáng hẳn.
var _base_dim := 0.0
## Mức tối do dim_world() yêu cầu (ulti, cutscene); thế giới tối theo max(_req_dim, _base_dim).
var _req_dim := 0.0
var _ambient_env: Environment
## Bầu trời: stylized_sky.gdshader đọc global sky_dim / sky_tint; sky khác (ProceduralSkyMaterial…)
## thì giảm Environment.background_energy_multiplier.
var _sky_dim := 0.0
var _sky_tint := Color.WHITE
var _sky_tween: Tween
var _bg_energy := -1.0
var _bg_env: Environment
var _freeze_until := 0.0
var _freezing := false  
var _flash_rect: ColorRect
var _flash_tween: Tween
var _tint_rect: ColorRect
var _tint_tween: Tween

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
	_ensure_global(&"sky_dim", RenderingServer.GLOBAL_VAR_TYPE_FLOAT, 0.0)
	_ensure_global(&"sky_tint", RenderingServer.GLOBAL_VAR_TYPE_COLOR, Color.WHITE)
	_set_dim(0.0)
	_set_sky_dim(0.0)
	_set_sky_tint(Color.WHITE)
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

## Làm tối thế giới tới amount (0 → 1) trong fade giây thật (không sáng hơn mức tối nền).
func dim_world(amount: float, fade := 0.2) -> void:
	_req_dim = amount
	await _tween_dim(maxf(amount, _base_dim), fade)

## Trả thế giới về độ sáng bình thường (hoặc về mức tối nền nếu đang có, xem set_phase_darkness).
func undim(fade := 0.2) -> void:
	_req_dim = 0.0
	await _tween_dim(_base_dim, fade)
	if _req_dim <= 0.0 and _base_dim <= 0.0:
		_light_energy.clear()
		_ambient = -1.0

## Mức tối nền giữ lâu (vd. trời tối dần theo giai đoạn boss): thế giới (mặt trời, ánh sáng môi trường,
## sprite) tối world_amount, bầu trời tối sky_amount và ám màu tint. Các dim_world / undim ngắn của
## chiêu, cutscene vẫn chạy chồng lên và trả về mức này. Gọi clear_phase_darkness() để sáng lại.
func set_phase_darkness(world_amount: float, sky_amount: float, tint := Color.WHITE, fade := 2.0) -> void:
	_base_dim = clampf(world_amount, 0.0, 1.0)
	_tween_dim(maxf(_req_dim, _base_dim), fade)
	_tween_sky(clampf(sky_amount, 0.0, 1.0), tint, fade)

func clear_phase_darkness(fade := 2.0) -> void:
	set_phase_darkness(0.0, 0.0, Color.WHITE, fade)

func _tween_dim(target: float, fade: float) -> void:
	fade = maxf(fade, 0.001)
	var tw := create_tween().set_ignore_time_scale(true).set_parallel(true)
	tw.tween_method(_set_dim, _get_dim(), target, fade)
	for light in get_tree().get_nodes_in_group(SUN_GROUP):
		if not _light_energy.has(light):
			_light_energy[light] = light.light_energy
	for light in _light_energy:
		if is_instance_valid(light):
			tw.tween_property(light, "light_energy", _light_energy[light] * (1.0 - target), fade)
	var env := _environment()
	if env:
		if _ambient < 0.0 or _ambient_env != env:
			_ambient = env.ambient_light_energy
			_ambient_env = env
		tw.tween_property(env, "ambient_light_energy", _ambient * (1.0 - target), fade)
	await tw.finished

func _tween_sky(amount: float, tint: Color, fade: float) -> void:
	fade = maxf(fade, 0.001)
	if _sky_tween and _sky_tween.is_valid():
		_sky_tween.kill()
	_sky_tween = create_tween().set_ignore_time_scale(true).set_parallel(true)
	_sky_tween.tween_method(_set_sky_dim, _sky_dim, amount, fade)
	_sky_tween.tween_method(_set_sky_tint, _sky_tint, tint, fade)
	var env := _environment()
	if env == null:
		return
	var shader_sky := env.sky != null and env.sky.sky_material is ShaderMaterial
	if shader_sky:
		return
	if _bg_energy < 0.0 or _bg_env != env:
		_bg_energy = env.background_energy_multiplier
		_bg_env = env
	_sky_tween.tween_property(env, "background_energy_multiplier", _bg_energy * (1.0 - amount * 0.8), fade)

## Chớp sáng toàn màn hình (vụ nổ lớn): hiện ngay ở độ đậm strength rồi mờ dần trong fade giây thật.
func flash(strength := 0.9, fade := 0.35, color := Color(1.0, 0.97, 0.88)) -> void:
	if _flash_rect == null or not TWFSettings.flash_enabled():
		return
	if _flash_tween and _flash_tween.is_valid():
		_flash_tween.kill()
	color.a = clampf(strength, 0.0, 1.0)
	_flash_rect.color = color
	_flash_rect.show()
	_flash_tween = create_tween().set_ignore_time_scale(true)
	_flash_tween.tween_property(_flash_rect, "color:a", 0.0, maxf(fade, 0.01))
	_flash_tween.tween_callback(_flash_rect.hide)   # như _tint_rect: trong suốt mà còn hiện thì vẫn tô cả màn hình

## Nhuộm màu cảnh 3D (không nhuộm HUD) rồi phai dần trong fade giây. Độ đậm = color.a.
func tint(color: Color, fade := 3.0) -> void:
	if _tint_rect == null or not TWFSettings.flash_enabled():
		return
	if _tint_tween and _tint_tween.is_valid():
		_tint_tween.kill()
	_tint_rect.color = color
	_tint_rect.show()
	_tint_tween = create_tween()
	_tint_tween.tween_property(_tint_rect, "color:a", 0.0, maxf(fade, 0.01))
	_tint_tween.tween_callback(_tint_rect.hide)   # ẩn hẳn: không tốn một lượt tô cả màn hình

## Tối sầm và đứng hình trong seconds giây thật rồi tự sáng lại (nhịp lặng trước cú nổ lớn).
func blackout(amount: float, seconds: float) -> void:
	dim_world(amount, 0.04)
	hitstop(seconds)
	await wait_real(seconds)
	undim(0.08)

func _make_flash_layer() -> void:
	_flash_rect = _make_rect(100)                # trên HUD và hộp thoại
	_flash_rect.hide()
	_tint_rect = _make_rect(-1)                  # dưới HUD, trên cảnh 3D
	_tint_rect.hide()

func _make_rect(layer_index: int) -> ColorRect:
	var layer := CanvasLayer.new()
	layer.layer = layer_index
	add_child(layer)
	var rect := ColorRect.new()
	rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rect.color = Color(1, 1, 1, 0)
	layer.add_child(rect)
	return rect

## Chờ seconds giây thật (vẫn chạy khi time_scale = 0).
func wait_real(seconds: float) -> void:
	await get_tree().create_timer(seconds, true, false, true).timeout

func _set_dim(v: float) -> void:
	_dim = v
	RenderingServer.global_shader_parameter_set(&"world_dim", v)

func _get_dim() -> float:
	return _dim

func _set_sky_dim(v: float) -> void:
	_sky_dim = v
	RenderingServer.global_shader_parameter_set(&"sky_dim", v)

func _set_sky_tint(c: Color) -> void:
	_sky_tint = c
	RenderingServer.global_shader_parameter_set(&"sky_tint", c)

## Shader global chưa khai báo trong Project Settings thì tạo lúc chạy (tránh lỗi khi set).
func _ensure_global(param: StringName, type: RenderingServer.GlobalShaderParameterType, value: Variant) -> void:
	if not RenderingServer.global_shader_parameter_get_list().has(param):
		RenderingServer.global_shader_parameter_add(param, type, value)

func _environment() -> Environment:
	var world := get_viewport().find_world_3d()
	return world.environment if world else null
