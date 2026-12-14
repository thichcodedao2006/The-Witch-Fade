class_name CheckpointPillarVisual
extends Node3D

## Điều khiển hình ảnh 2 trạng thái cho trụ checkpoint (Ngủ/Khép <-> Kích hoạt/Nâng chóp đá):
##   - Chỉ 1 trụ khớp GameManager.F_CP_ID trong WorldState mới ở trạng thái Kích hoạt.
##   - Khi Ngủ: khối chóp đá vỡ hạ khép lên 4 trụ góc, tinh thể tối thu nhỏ bên trong, tự ngủ _process().
##   - Khi Kích hoạt: tinh thể bừng sáng & xoay nhẹ, nâng bổng khối chóp đá lơ lửng ngược nhịp,
##     bật OmniLight3D và hạt sao 4 cánh.
##   - Hỗ trợ đổi màu ánh sáng theo 5 hệ Ngũ Hành hoặc màu tùy chỉnh mà không cần tạo thêm texture.

enum ColorPreset {
	WARM_AMBER,
	MOC,
	HOA,
	THO,
	KIM,
	THUY,
	CUSTOM,
}

const PRESET_COLORS: Dictionary = {
	ColorPreset.WARM_AMBER: {
		"core": Color(1.00, 0.95, 0.76),
		"mid": Color(0.98, 0.69, 0.18),
		"light": Color(1.00, 0.72, 0.26),
	},
	ColorPreset.MOC: {
		"core": Color(0.84, 1.00, 0.88),
		"mid": Color(0.24, 0.86, 0.46),
		"light": Color(0.30, 0.92, 0.50),
	},
	ColorPreset.HOA: {
		"core": Color(1.00, 0.88, 0.68),
		"mid": Color(1.00, 0.35, 0.13),
		"light": Color(1.00, 0.42, 0.18),
	},
	ColorPreset.THO: {
		"core": Color(1.00, 0.93, 0.74),
		"mid": Color(0.86, 0.60, 0.20),
		"light": Color(0.92, 0.66, 0.25),
	},
	ColorPreset.KIM: {
		"core": Color(1.00, 1.00, 1.00),
		"mid": Color(0.76, 0.85, 0.98),
		"light": Color(0.85, 0.91, 1.00),
	},
	ColorPreset.THUY: {
		"core": Color(0.84, 0.97, 1.00),
		"mid": Color(0.22, 0.66, 1.00),
		"light": Color(0.32, 0.76, 1.00),
	},
}

const DORMANT_ALBEDO := Color(0.15, 0.16, 0.20)
const DORMANT_EMISSION_ENERGY := 0.04

@export_group("Tham chiếu Node")
@export var rest_point: RestPoint
@export var capstone_node: Node3D
@export var crystal_node: MeshInstance3D
@export var crystal_light: OmniLight3D
@export var sparkles_particles: GPUParticles3D
@export var pulse_ring_mesh: MeshInstance3D

@export_group("Màu lõi phép")
@export var color_preset: ColorPreset = ColorPreset.WARM_AMBER:
	set(v):
		color_preset = v
		if is_node_ready():
			_refresh_palette()
			_apply_visuals(0.0)
@export var custom_color: Color = Color(1.0, 0.72, 0.24):
	set(v):
		custom_color = v
		if is_node_ready() and color_preset == ColorPreset.CUSTOM:
			_refresh_palette()
			_apply_visuals(0.0)

@export_group("Chuyển động & Ánh sáng")
@export var dormant_capstone_y: float = 1.38
@export var active_capstone_y: float = 1.82
@export var dormant_crystal_y: float = 1.13
@export var active_crystal_y: float = 1.39
@export var dormant_crystal_scale: float = 0.74
@export var crystal_spin_speed: float = 0.70
@export var bob_speed: float = 2.2
@export var crystal_bob_amp: float = 0.032
@export var capstone_bob_amp: float = 0.024
@export var transition_speed: float = 3.2
@export var active_light_energy: float = 1.65
@export var active_emission_energy: float = 0.78

var _crystal_mat: StandardMaterial3D
var _ring_mat: StandardMaterial3D
var _sparkle_mat: StandardMaterial3D

var _core_col: Color = Color.WHITE
var _mid_col: Color = Color.WHITE
var _light_col: Color = Color.WHITE

var _target_active: bool = false
var _lit_mix: float = 0.0
var _pulse: float = 0.0
var _time: float = 0.0


func _ready() -> void:
	_setup_unique_materials()
	_refresh_palette()

	if rest_point != null:
		if not rest_point.rested.is_connected(_on_rested):
			rest_point.rested.connect(_on_rested)
		if rest_point.checkpoint_id == "":
			push_warning("%s: RestPoint chưa đặt checkpoint_id — nên đặt ID riêng cho từng trụ." % get_parent().name)
	else:
		push_warning("%s: chưa gán rest_point cho CheckpointPillarVisual." % name)

	if not EventBus.flag_changed.is_connected(_on_flag_changed):
		EventBus.flag_changed.connect(_on_flag_changed)

	_target_active = _is_this_checkpoint_active()
	_lit_mix = 1.0 if _target_active else 0.0
	_pulse = 0.0
	_apply_visuals(0.0)
	set_process(_target_active)


func _process(delta: float) -> void:
	_time += delta
	var target_val: float = 1.0 if _target_active else 0.0
	_lit_mix = move_toward(_lit_mix, target_val, delta * transition_speed)
	if _pulse > 0.0:
		_pulse = maxf(0.0, _pulse - delta * 1.15)

	_apply_visuals(delta)

	if not _target_active and _lit_mix <= 0.001 and _pulse <= 0.001:
		_lit_mix = 0.0
		_pulse = 0.0
		_apply_visuals(0.0)
		set_process(false)


func set_active_visual(active: bool, instant: bool = false) -> void:
	_target_active = active
	if instant:
		_lit_mix = 1.0 if active else 0.0
		_apply_visuals(0.0)
		set_process(active or _pulse > 0.0)
	else:
		set_process(true)


func trigger_rest_pulse() -> void:
	_target_active = true
	_pulse = 1.0
	set_process(true)


func _on_rested(_by: Node3D) -> void:
	trigger_rest_pulse()


func _on_flag_changed(flag: String, _value: Variant) -> void:
	if flag != GameManager.F_CP_ID:
		return
	var should_be_active: bool = _is_this_checkpoint_active()
	if should_be_active != _target_active:
		set_active_visual(should_be_active, false)


func _is_this_checkpoint_active() -> bool:
	if rest_point == null:
		return false
	return rest_point.is_active_checkpoint()


func _setup_unique_materials() -> void:
	if crystal_node != null:
		var src_mat: Material = crystal_node.material_override
		if src_mat == null and crystal_node.mesh != null and crystal_node.mesh.get_surface_count() > 0:
			src_mat = crystal_node.mesh.surface_get_material(0)
		if src_mat is StandardMaterial3D:
			_crystal_mat = src_mat.duplicate() as StandardMaterial3D
			crystal_node.material_override = _crystal_mat

	if pulse_ring_mesh != null:
		var src_ring: Material = pulse_ring_mesh.material_override
		if src_ring is StandardMaterial3D:
			_ring_mat = src_ring.duplicate() as StandardMaterial3D
			pulse_ring_mesh.material_override = _ring_mat

	if sparkles_particles != null and sparkles_particles.draw_pass_1 != null:
		var quad := sparkles_particles.draw_pass_1.duplicate() as QuadMesh
		if quad != null and quad.material is StandardMaterial3D:
			_sparkle_mat = quad.material.duplicate() as StandardMaterial3D
			quad.material = _sparkle_mat
			sparkles_particles.draw_pass_1 = quad


func _refresh_palette() -> void:
	if color_preset == ColorPreset.CUSTOM:
		_mid_col = custom_color
		_core_col = custom_color.lightened(0.55)
		_light_col = custom_color.lightened(0.12)
	else:
		var p: Dictionary = PRESET_COLORS.get(color_preset, PRESET_COLORS[ColorPreset.WARM_AMBER])
		_core_col = p["core"]
		_mid_col = p["mid"]
		_light_col = p["light"]

	if _sparkle_mat != null:
		_sparkle_mat.albedo_color = _core_col
	if crystal_light != null:
		crystal_light.light_color = _light_col


func _apply_visuals(delta: float) -> void:
	var e: float = _lit_mix * _lit_mix * (3.0 - 2.0 * _lit_mix)
	var shimmer: float = sin(_time * 4.1)

	if crystal_node != null:
		var cry_bob: float = sin(_time * bob_speed) * crystal_bob_amp * e
		crystal_node.position.y = lerpf(dormant_crystal_y, active_crystal_y, e) + cry_bob
		var sc: float = lerpf(dormant_crystal_scale, 1.0, e) + _pulse * 0.14
		crystal_node.scale = Vector3(sc, sc, sc)
		if e > 0.02 and delta > 0.0:
			crystal_node.rotation.y += delta * crystal_spin_speed * e

	if capstone_node != null:
		var cap_bob: float = sin(_time * bob_speed + 2.3) * capstone_bob_amp * e
		capstone_node.position.y = lerpf(dormant_capstone_y, active_capstone_y, e) + cap_bob
		capstone_node.rotation.z = sin(_time * 1.35) * 0.022 * e

	if _crystal_mat != null:
		_crystal_mat.albedo_color = DORMANT_ALBEDO.lerp(_mid_col, e)
		_crystal_mat.emission = _mid_col.lerp(_core_col, 0.25 + _pulse * 0.65)
		_crystal_mat.emission_energy_multiplier = lerpf(
			DORMANT_EMISSION_ENERGY,
			active_emission_energy + shimmer * 0.10,
			e
		) + _pulse * 1.65

	if crystal_light != null:
		var energy: float = e * (active_light_energy + shimmer * 0.12) + _pulse * 2.4
		crystal_light.visible = energy > 0.02
		crystal_light.light_energy = maxf(energy, 0.0)
		if crystal_node != null:
			crystal_light.position.y = crystal_node.position.y

	if sparkles_particles != null:
		sparkles_particles.emitting = _target_active or _pulse > 0.15

	if pulse_ring_mesh != null:
		var show_ring: bool = _pulse > 0.01
		pulse_ring_mesh.visible = show_ring
		if show_ring:
			var progress: float = 1.0 - _pulse
			var ring_scale: float = lerpf(0.65, 2.45, progress)
			pulse_ring_mesh.scale = Vector3(ring_scale, 1.0, ring_scale)
			if _ring_mat != null:
				_ring_mat.albedo_color = Color(_light_col.r, _light_col.g, _light_col.b, _pulse * 0.72)
