class_name SeeThroughTarget
extends Node3D

## Nhận các SeeThroughZone người chơi đang đứng, làm mờ dần vật cản của từng vùng,
## rồi gửi cho shader qua global uniform fade_zone_0..3 = vec4(x, z, bán kính, độ mờ 0..1).

const SLOT_PARAMS: Array[StringName] = [&"fade_zone_0", &"fade_zone_1", &"fade_zone_2", &"fade_zone_3"]

## Thời gian vật cản mờ đi / hiện lại (giây).
@export var fade_time := 0.25

var _zones: Array[SeeThroughZone] = []
## SeeThroughZone -> độ mờ hiện tại (0..1). Giữ cả vùng vừa rời để nó hiện lại từ từ.
var _fades: Dictionary = {}

func _process(delta: float) -> void:
	var step := delta / maxf(fade_time, 0.001)
	for zone in _fades.keys():
		if not is_instance_valid(zone):
			_fades.erase(zone)
			continue
		var target := 1.0 if _zones.has(zone) else 0.0
		_fades[zone] = move_toward(_fades[zone], target, step)
		if target == 0.0 and _fades[zone] <= 0.0:
			_fades.erase(zone)
	_push_to_shader()
	RenderingServer.global_shader_parameter_set(&"player_world_pos", global_position)

func add_zone(zone: SeeThroughZone) -> void:
	if not _zones.has(zone):
		_zones.append(zone)
	if not _fades.has(zone):
		_fades[zone] = 0.0

func remove_zone(zone: SeeThroughZone) -> void:
	_zones.erase(zone)

func _push_to_shader() -> void:
	var zones := _fades.keys()
	# Quá 4 vùng cùng lúc thì ưu tiên vùng đang mờ nhiều nhất
	zones.sort_custom(func(a, b): return _fades[a] > _fades[b])
	for i in SLOT_PARAMS.size():
		var v := Vector4.ZERO
		if i < zones.size():
			var z := zones[i] as SeeThroughZone
			var c := z.get_fade_center()
			v = Vector4(c.x, c.z, z.fade_radius, _fades[z])
		RenderingServer.global_shader_parameter_set(SLOT_PARAMS[i], v)
