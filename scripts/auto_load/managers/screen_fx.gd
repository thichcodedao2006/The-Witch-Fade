# res://core/screen_fx.gd  → Autoload "ScreenFX"
extends Node

## Hiệu ứng toàn màn hình: dừng hình (hitstop), làm tối thế giới (ulti, cutscene).
## Mọi thời gian ở đây tính theo GIÂY THẬT, không bị ảnh hưởng khi game đang dừng hình.

## Nhóm chứa đèn chính của map (DirectionalLight3D). Đèn trong nhóm này bị giảm sáng khi tối.
const SUN_GROUP := &"sun"

var _light_energy: Dictionary = {}     # đèn -> cường độ gốc
var _ambient := -1.0
var _dim := 0.0       

func _ready() -> void:
	_set_dim(0.0)

## Dừng hình trong seconds giây thật.
func hitstop(seconds: float) -> void:
	Engine.time_scale = 0.0
	await wait_real(seconds)
	Engine.time_scale = 1.0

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
