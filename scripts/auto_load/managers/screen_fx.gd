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

func _ready() -> void:
	_set_dim(0.0)
	_make_flash_layer()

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
	if _flash_rect == null:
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
