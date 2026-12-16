class_name MocShrine
extends Node3D

## Đài tế đàn lộ thiên (Miếu thờ Mộc Hươu) trên núi (vị trí 7 — MQ-MOC-06C / MQ-MOC-07).
## 3 trạng thái trực quan điều khiển trực tiếp từ script hoặc đồng bộ qua cờ WorldState:
##   - ABANDONED:        Hoang phế (ẩn lễ vật/Nước Thần, tắt rune, tắt đèn & hạt, ngủ _process).
##   - OFFERINGS_PLACED: Đã đặt lễ vật & Nước Thần (hiện khay lễ vật + Nước Thần phát sáng dịu).
##   - RITUAL_ACTIVE:    Đang cử hành nghi lễ (rune & Nước Thần bừng sáng xanh Mộc, đèn thở, hạt linh khí bay lên).

signal state_changed(new_state: State)
signal shrine_interacted(by: Node3D)

enum State {
	ABANDONED,
	OFFERINGS_PLACED,
	RITUAL_ACTIVE,
}

const SURFACE_WATER := 0
const SURFACE_OFFERINGS := 1
const SURFACE_RUNES := 2

const WATER_OFFERING_EMISSION := 0.35
const WATER_RITUAL_EMISSION := 1.45
const RUNE_RITUAL_EMISSION := 2.25

@export_group("Trạng thái & Cờ WorldState")
@export var initial_state: State = State.ABANDONED
## Cờ tự động chuyển sang OFFERINGS_PLACED khi bật (trống = điều khiển thủ công qua code).
@export var offerings_flag: String = ""
## Cờ tự động chuyển sang RITUAL_ACTIVE khi bật (ưu tiên cao hơn offerings_flag).
@export var ritual_active_flag: String = ""
@export var prompt_text: String = "Cử hành nghi lễ"
## Tắt tương tác khi chưa có quest yêu cầu (script quest/cutscene bật lại khi cần).
@export var interact_enabled_on_ready: bool = false

@export_group("Ánh sáng & Chuyển cảnh")
@export var offering_light_energy: float = 0.70
@export var ritual_light_energy: float = 3.20
@export var transition_speed: float = 2.6

@export_group("Tham chiếu Node")
@export var ritual_props_mesh: MeshInstance3D
@export var altar_light: OmniLight3D
@export var spirit_particles: GPUParticles3D
@export var interactable: Interactable
@export var altar_center: Marker3D
@export var keeper_stand_point: Marker3D
@export var player_stand_point: Marker3D

var current_state: State = State.ABANDONED

var _water_mat: StandardMaterial3D
var _rune_mat: StandardMaterial3D
var _ritual_mix: float = 0.0
var _offering_mix: float = 0.0
var _time: float = 0.0


func _ready() -> void:
	_setup_unique_materials()

	if interactable != null:
		interactable.prompt_text = prompt_text
		interactable.enabled = interact_enabled_on_ready
		if not interactable.interacted.is_connected(_on_interacted):
			interactable.interacted.connect(_on_interacted)

	if offerings_flag != "" or ritual_active_flag != "":
		if not EventBus.flag_changed.is_connected(_on_flag_changed):
			EventBus.flag_changed.connect(_on_flag_changed)

	var resolved := _resolve_state_from_flags()
	set_state(resolved, true)


func _process(delta: float) -> void:
	_time += delta
	var target_off := 1.0 if current_state != State.ABANDONED else 0.0
	var target_rit := 1.0 if current_state == State.RITUAL_ACTIVE else 0.0

	_offering_mix = move_toward(_offering_mix, target_off, delta * transition_speed)
	_ritual_mix = move_toward(_ritual_mix, target_rit, delta * transition_speed)
	_apply_visuals()

	if current_state == State.ABANDONED and _offering_mix <= 0.001 and _ritual_mix <= 0.001:
		_offering_mix = 0.0
		_ritual_mix = 0.0
		_apply_visuals()
		set_process(false)


func set_state(new_state: State, instant: bool = false) -> void:
	var changed := new_state != current_state
	current_state = new_state
	if instant:
		_offering_mix = 1.0 if current_state != State.ABANDONED else 0.0
		_ritual_mix = 1.0 if current_state == State.RITUAL_ACTIVE else 0.0
		_apply_visuals()
		set_process(current_state != State.ABANDONED)
	else:
		set_process(true)
	if changed:
		state_changed.emit(current_state)


func set_offerings_placed(instant: bool = false) -> void:
	set_state(State.OFFERINGS_PLACED, instant)


func start_ritual(instant: bool = false) -> void:
	set_state(State.RITUAL_ACTIVE, instant)


func stop_ritual(keep_offerings: bool = true, instant: bool = false) -> void:
	set_state(State.OFFERINGS_PLACED if keep_offerings else State.ABANDONED, instant)


func set_interact_enabled(enabled: bool, new_prompt: String = "") -> void:
	if interactable == null:
		return
	if new_prompt != "":
		prompt_text = new_prompt
		interactable.prompt_text = new_prompt
	interactable.enabled = enabled
	if not enabled:
		interactable.hide_interact()


func _resolve_state_from_flags() -> State:
	if ritual_active_flag != "" and WorldState.is_set(ritual_active_flag):
		return State.RITUAL_ACTIVE
	if offerings_flag != "" and WorldState.is_set(offerings_flag):
		return State.OFFERINGS_PLACED
	return initial_state


func _on_flag_changed(flag: String, _value: Variant) -> void:
	if flag != offerings_flag and flag != ritual_active_flag:
		return
	set_state(_resolve_state_from_flags(), false)


func _on_interacted(by: Node3D) -> void:
	shrine_interacted.emit(by)


func _setup_unique_materials() -> void:
	if ritual_props_mesh == null or ritual_props_mesh.mesh == null:
		return
	var mesh := ritual_props_mesh.mesh
	if mesh.get_surface_count() > SURFACE_WATER:
		var src_w := ritual_props_mesh.get_active_material(SURFACE_WATER)
		if src_w is StandardMaterial3D:
			_water_mat = src_w.duplicate() as StandardMaterial3D
			ritual_props_mesh.set_surface_override_material(SURFACE_WATER, _water_mat)
	if mesh.get_surface_count() > SURFACE_RUNES:
		var src_r := ritual_props_mesh.get_active_material(SURFACE_RUNES)
		if src_r is StandardMaterial3D:
			_rune_mat = src_r.duplicate() as StandardMaterial3D
			ritual_props_mesh.set_surface_override_material(SURFACE_RUNES, _rune_mat)


func _apply_visuals() -> void:
	var off_e := _offering_mix * _offering_mix * (3.0 - 2.0 * _offering_mix)
	var rit_e := _ritual_mix * _ritual_mix * (3.0 - 2.0 * _ritual_mix)
	var pulse := sin(_time * 3.4) * 0.5 + 0.5

	if ritual_props_mesh != null:
		ritual_props_mesh.visible = off_e > 0.01 or rit_e > 0.01

	if _water_mat != null:
		var w_em := lerpf(WATER_OFFERING_EMISSION, WATER_RITUAL_EMISSION + pulse * 0.35, rit_e) * off_e
		_water_mat.emission_energy_multiplier = w_em
		_water_mat.albedo_color = Color(0.24, 0.72, 0.62, 0.92).lerp(Color(0.46, 0.98, 0.78, 0.96), rit_e)

	if _rune_mat != null:
		var r_alpha := lerpf(0.0, 0.96, rit_e)
		_rune_mat.albedo_color = Color(0.32, 0.96, 0.56, r_alpha)
		_rune_mat.emission_energy_multiplier = lerpf(0.0, RUNE_RITUAL_EMISSION + pulse * 0.65, rit_e)

	if altar_light != null:
		var energy := lerpf(0.0, offering_light_energy, off_e)
		energy = lerpf(energy, ritual_light_energy + pulse * 0.45, rit_e)
		altar_light.visible = energy > 0.02
		altar_light.light_energy = maxf(energy, 0.0)
		altar_light.omni_range = lerpf(5.5, 13.5, rit_e)

	if spirit_particles != null:
		spirit_particles.emitting = current_state == State.RITUAL_ACTIVE
