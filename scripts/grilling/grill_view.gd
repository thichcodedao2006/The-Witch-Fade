class_name GrillView
extends Node3D

## Phần nhìn và nghe của bếp nướng: con cá trên gậy, ngọn lửa, khói, tia lửa, tiếng xèo.
## Chỉ vẽ theo số liệu GrillCooking mà GrillSpot đưa cho, không quyết định gì về luật chơi.

@export var skewer: Node3D
@export var fish_mesh: MeshInstance3D
@export var flame: Node3D
@export var glow: OmniLight3D
@export var backdrop: MeshInstance3D
@export_group("Khói và tia lửa")
@export var light_smoke: CPUParticles3D
@export var dark_smoke: CPUParticles3D
@export var fish_sparks: CPUParticles3D
@export var flare_sparks: CPUParticles3D
@export_group("Âm thanh")
@export var fire_sound: AudioStreamPlayer
@export var sizzle_sound: AudioStreamPlayer
@export_range(0.0, 1.0) var fire_volume := 0.7
@export_range(0.0, 1.0) var sizzle_volume := 0.45
@export_group("Nhấc cá")
## Gậy dịch bao xa khi nhấc cá khỏi lửa (về phía máy quay).
@export var lift_offset := Vector3(0.0, 0.12, 0.75)
@export_range(0.0, 1.0) var backdrop_strength := 0.62

const FADE_TIME := 0.5
const NUDGE_TIME := 0.25
## Bốc khói đen từ lúc còn cách ngưỡng cháy bao nhiêu.
const SMOKE_EARLY := 0.14

var _cooking: GrillCooking
var _time := 0.0
var _lift := 0.0
var _nudge := 0.0
var _done := false
var _burnt := false
var _angle := 0.0
var _active := false
var _rest := Vector3.ZERO
var _flame_scale := Vector3.ONE
var _glow_energy := 1.0
var _fade: Tween


func _ready() -> void:
	_rest = skewer.position
	_flame_scale = flame.scale
	_glow_energy = glow.light_energy
	fish_mesh.visible = false
	backdrop.visible = false
	set_process(false)


## Bật khi người chơi vào bếp, tắt khi rời đi.
func set_active(on: bool) -> void:
	_active = on
	set_process(true)                            # tắt rồi vẫn chạy tiếp cho tới khi mờ hết
	if on:
		for s: AudioStreamPlayer in [fire_sound, sizzle_sound]:
			s.volume_linear = 0.0
			s.play()
		backdrop.visible = true
	else:
		clear_fish()
	if _fade and _fade.is_valid():
		_fade.kill()
	_fade = create_tween().set_parallel(true)
	_fade.tween_method(_set_backdrop, _backdrop_amount(), backdrop_strength if on else 0.0, FADE_TIME)
	_fade.tween_property(fire_sound, "volume_linear", fire_volume if on else 0.0, FADE_TIME)
	if not on:
		_fade.tween_property(sizzle_sound, "volume_linear", 0.0, FADE_TIME)
		_fade.chain().tween_callback(_sleep)


## Cắm con cá sống lên gậy (lúc đang chọn cá).
func show_fish(data: GrillFishData) -> void:
	_cooking = null
	_done = false
	_lift = 0.0
	_angle = 0.3
	fish_mesh.mesh = data.mesh
	fish_mesh.visible = true
	_paint(PackedFloat32Array(), GrillCooking.BURNT_BASE)


func start(cooking: GrillCooking) -> void:
	_cooking = cooking
	_done = false
	_lift = 0.0


func clear_fish() -> void:
	_cooking = null
	_done = false
	fish_mesh.visible = false
	for p: CPUParticles3D in [light_smoke, dark_smoke, fish_sparks, flare_sparks]:
		p.emitting = false


## Nhấc hụt vì còn mặt sống: con cá nảy nhẹ rồi về chỗ cũ.
func nudge() -> void:
	_nudge = NUDGE_TIME


## Nhấc cá khỏi lửa, đưa lại gần cho người chơi ngắm. Cháy thì lật mặt cháy ra trước.
func finish(burnt: bool) -> void:
	_done = true
	_burnt = burnt
	_angle = _cooking.angle if _cooking else _angle


func _process(delta: float) -> void:
	_time += delta
	var power := _cooking.flame if _cooking else 1.0
	flame.scale = _flame_scale * Vector3(0.85 + 0.15 * _swell(power), _swell(power), 0.85 + 0.15 * _swell(power))
	glow.light_energy = _glow_energy * power * (0.9 + 0.1 * sin(_time * 17.0) + 0.06 * sin(_time * 31.0))
	if not _active:
		return
	_place_skewer(delta)
	var hot := _cooking.hottest() if _cooking else 0.0
	var burn := _cooking.burn_at if _cooking else GrillCooking.BURNT_BASE
	if _cooking:
		_paint(_cooking.heat, burn)
	var cooking := _cooking != null and not _done
	dark_smoke.emitting = cooking and hot > burn - SMOKE_EARLY
	fish_sparks.emitting = dark_smoke.emitting
	light_smoke.emitting = cooking and hot > 0.45 and not dark_smoke.emitting
	flare_sparks.emitting = cooking and (_cooking.warning or power > 1.3)
	var sizzle := clampf((hot - 0.15) / 0.6, 0.0, 1.0) * (0.75 + 0.25 * power) if cooking else 0.0
	sizzle_sound.volume_linear = lerpf(sizzle_sound.volume_linear, sizzle * sizzle_volume, minf(1.0, delta * 8.0))


func _place_skewer(delta: float) -> void:
	_lift = lerpf(_lift, 1.0 if _done else 0.0, minf(1.0, delta * 5.0))
	_nudge = maxf(0.0, _nudge - delta)
	if not _done:
		if _cooking:
			_angle = _cooking.angle
	elif _burnt:
		var show_side := PI / 2.0 - _cooking.hottest_side() * TAU / GrillCooking.SIDES
		show_side += roundf((_angle - show_side) / TAU) * TAU
		_angle = lerpf(_angle, show_side + sin(_time * 1.1) * 0.35, minf(1.0, delta * 4.0))
	else:
		_angle += delta * 0.7
	skewer.position = _rest + lift_offset * _lift + Vector3.UP * sin(_nudge / NUDGE_TIME * PI) * 0.05
	skewer.rotation.x = _angle


func _swell(power: float) -> float:
	return 1.0 + (power - 1.0) * 0.2


func _paint(heat: PackedFloat32Array, burn_at: float) -> void:
	var m := fish_mesh.material_override as ShaderMaterial
	if heat.is_empty():
		heat.resize(GrillCooking.SIDES)
	m.set_shader_parameter(&"heat", heat)
	m.set_shader_parameter(&"burn_at", burn_at)


func _backdrop_amount() -> float:
	return float((backdrop.material_override as ShaderMaterial).get_shader_parameter(&"amount"))


func _set_backdrop(v: float) -> void:
	(backdrop.material_override as ShaderMaterial).set_shader_parameter(&"amount", v)


func _sleep() -> void:
	backdrop.visible = false
	fire_sound.stop()
	sizzle_sound.stop()
	flame.scale = _flame_scale
	glow.light_energy = _glow_energy
	set_process(false)
