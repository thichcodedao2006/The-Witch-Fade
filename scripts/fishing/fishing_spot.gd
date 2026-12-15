class_name FishingSpot
extends Node3D

## Điểm câu cá ven hồ. Gắn Interactable (bấm E để vào chế độ câu cá).
## Yêu cầu người chơi sở hữu vật phẩm cần câu (can_cau) trong ItemInventory.
## Luồng câu liên tục (chỉ thoát hẳn khi bấm Esc):
##   1. Thả câu → chờ cá cắn → nhấp E trong cửa sổ hook_window để giật cần.
##   2. Kéo cá (Circular Gauge + Mash): nhấp E liên tục đẩy kim vào Target Zone.
##   3. Câu được cá cũ → sau kết quả tự thả câu lượt mới (~0.4s); toast '+1' hiện ngay.
##   4. Câu được loài mới → mở thẻ 'LOÀI MỚI' → sau khi đóng tự thả câu lượt mới.
##   5. Câu hụt / bấm Esc khi đang kéo → về trạng thái READY ([F] Thả lại · [Esc] Dừng).

enum State {
	IDLE,
	READY,
	CASTING,
	WAITING,
	BITING,
	REELING,
	RESULT,
	DISCOVERY,
	RECAST_DELAY,
}

const DISCOVERED_FLAG_PREFIX := "fishing.discovered."
const TUTORIAL_DONE_FLAG := "fishing.tutorial_done"

@export var interactable: Interactable
@export var cast_point: Marker3D
@export var bobber_node: Node3D
@export var bobber_sprite: Sprite3D
@export var alert_sprite: Sprite3D
@export var ripple_sprite: Sprite3D
@export var extra_ripples: Array[Sprite3D] = []
@export var fish_shadow: AnimatedSprite3D
@export var splash_particles: CPUParticles3D
@export var line_mesh: MeshInstance3D

@export_group("Cấu hình câu cá")
@export var pool: FishingPool
@export var required_rod_id: StringName = &"can_cau"
@export var min_wait_time: float = 1.6
@export var max_wait_time: float = 3.4
@export var attract_radius: float = 14.0

@export_group("Giới hạn cá trong túi")
## Tổng số cá tối đa trong túi đồ trước khi cá gần như không cắn câu nữa.
@export var max_inventory_fish: int = 10
## Bắt đầu chờ lâu hơn từ mốc số cá thứ nhất (mặc định 8 con).
@export var slow_threshold_1: int = 8
@export var slow_wait_min_1: float = 5.5
@export var slow_wait_max_1: float = 8.5
## Chờ lâu hơn nữa từ mốc số cá thứ hai (mặc định 9 con).
@export var slow_threshold_2: int = 9
@export var slow_wait_min_2: float = 10.0
@export var slow_wait_max_2: float = 15.0
## Thời gian chờ khi đạt/vượt giới hạn (giây — vài phút để tránh ngồi câu mãi).
@export var full_wait_min: float = 180.0
@export var full_wait_max: float = 300.0
## Khoảng thời gian chờ ngắn trước mỗi lần nhân vật tự thoại khi túi đã đầy cá (giây).
@export var full_monologue_interval: float = 8.0
## Danh sách timeline Dialogic tự thoại lần lượt; đóng xong timeline cuối sẽ tự thu cần dừng câu.
@export var full_monologue_timelines: Array[String] = [
	"fishing_full_01",
	"fishing_full_02",
	"fishing_full_03",
]

@export_group("Kéo cá (Mash)")
## Góc tối đa kim có thể chạy tới (độ, tính từ 6 giờ theo chiều kim đồng hồ).
@export_range(180.0, 359.0, 1.0) var needle_max_deg: float = 350.0
## Vận tốc cộng thêm mỗi lần nhấp (độ/giây).
@export var tap_impulse: float = 150.0
## Gia tốc rơi của kim khi không nhấp (độ/giây²).
@export var needle_gravity: float = 620.0
@export var needle_max_speed: float = 420.0
## Tốc độ tăng tiến trình khi kim trong zone (tỉ lệ/giây).
@export var progress_gain: float = 0.25
## Tốc độ giảm tiến trình khi kim ngoài zone (tỉ lệ/giây).
@export var progress_drain: float = 0.15
@export var zone_min_deg: float = 60.0
@export var zone_max_deg: float = 300.0
## Thời gian khựng khi chuyển phase (giây).
@export var phase_transition_time: float = 0.4
## Còn bao nhiêu giây thì Gauge nháy đỏ cảnh báo.
@export var time_warning: float = 3.0

@export_group("Kết quả & Lượt mới")
@export var success_result_time: float = 0.9
@export var fail_result_time: float = 0.8
## Thời gian nghỉ ngắn trước khi tự thả câu lượt mới sau khi câu được cá (giây).
@export var auto_recast_delay: float = 0.4
## Thẻ "Loài mới" tự đóng sau (giây).
@export var discovery_auto_close: float = 5.0
## Khoảng khóa phím F ngắn khi thẻ vừa bay vào để tránh bấm nhầm lúc đang mash.
@export var discovery_min_show_time: float = 0.55

var _state: State = State.IDLE
var _player: PlayerCharacter = null
var _current_fish: FishEntry = null
var _state_timer: float = 0.0
var _discovery_elapsed: float = 0.0
var _nibble_timer: float = 0.0
var _bob_phase: float = 0.0
var _last_result_success: bool = false

var _reel: FishingReel = FishingReel.new()
var _pending_discovery: Dictionary = {}

var _bobber_start_pos: Vector3 = Vector3.ZERO
var _bobber_target_pos: Vector3 = Vector3.ZERO
var _cast_elapsed: float = 0.0
var _cast_duration: float = 0.42
var _attracted_fish: Array[AmbientCritter] = []
var _line_imm: ImmediateMesh = null

# Hiệu ứng bóng cá cắn câu & mặt nước động đậy
var _ripple_pool: Array[Sprite3D] = []
var _ripple_tweens: Dictionary = {}
var _ripple_idx: int = 0
var _water_fx_timer: float = 0.0
var _wait_duration: float = 2.5
var _shadow_angle: float = 0.0
var _shadow_scale: float = 1.0
var _shadow_lunge: float = 0.0
var _shadow_fade_tween: Tween

# Trạng thái giới hạn cá trong túi & tự thoại
var _is_inventory_full: bool = false
var _monologue_stage: int = 0
var _monologue_timer: float = 0.0
var _in_monologue: bool = false
var _active_monologue_timeline: String = ""


func _ready() -> void:
	add_to_group(&"esc_menu_blocker")    # đang câu (unhandled_input bật) thì Esc không bật menu Cài đặt
	if interactable:
		interactable.interacted.connect(_on_interacted)
	if line_mesh:
		_line_imm = ImmediateMesh.new()
		line_mesh.mesh = _line_imm
	if ripple_sprite:
		_ripple_pool.append(ripple_sprite)
	for r in extra_ripples:
		if r and not _ripple_pool.has(r):
			_ripple_pool.append(r)
	_set_visuals_active(false)
	set_process(false)
	set_process_unhandled_input(false)


func _on_interacted(by: Node3D) -> void:
	if _state != State.IDLE or DialogManager.is_running():
		return
	var player := by as PlayerCharacter
	if player == null:
		return

	var inv := ItemInventory.of_player(get_tree())
	if inv == null or (required_rod_id != &"" and not inv.has(required_rod_id)):
		var rod_data := ItemDB.get_item(required_rod_id)
		var icon: Texture2D = rod_data.icon if rod_data else null
		EventBus.toast_requested.emit(
			icon,
			"Chưa có cần câu",
			"Hãy gặp Lão Ngư Dân bên bờ hồ để nhận cần câu",
			"warn"
		)
		return

	if pool == null:
		push_warning("FishingSpot (%s): chưa gán FishingPool" % name)
		return

	if pool.roll_fish() == null:
		push_warning("FishingSpot (%s): FishingPool không có loài cá nào" % name)
		return

	_begin_session(player)


func _begin_session(player: PlayerCharacter) -> void:
	_player = player
	_player.set_controls_enabled(false)
	_face_player_toward_water()

	_is_inventory_full = false
	_monologue_stage = 0
	_monologue_timer = 0.0
	_in_monologue = false
	_active_monologue_timeline = ""

	if _player.hurt_area and not _player.hurt_area.hit_received.is_connected(_on_player_hurt):
		_player.hurt_area.hit_received.connect(_on_player_hurt)

	if interactable:
		interactable.enabled = false
		interactable.hide_interact()

	set_process(true)
	set_process_unhandled_input(true)
	_start_cast()


## Bắt đầu một lượt thả câu mới trong cùng phiên câu (không thoát về IDLE).
func _start_cast() -> void:
	if pool == null:
		_cleanup_to_idle()
		return
	_current_fish = pool.roll_fish()
	if _current_fish == null:
		_cleanup_to_idle()
		return

	_is_inventory_full = not _is_tutorial_active() and _count_fish_in_inventory() >= max_inventory_fish
	_bobber_start_pos = _get_rod_tip_world()
	_bobber_target_pos = cast_point.global_position if cast_point else (global_position + Vector3(0.0, -0.8, 3.0))
	_cast_elapsed = 0.0
	_bob_phase = 0.0
	_pending_discovery = {}
	_last_result_success = false

	_set_visuals_active(true)
	if bobber_node:
		bobber_node.global_position = _bobber_start_pos
	if alert_sprite:
		alert_sprite.visible = false
	if ripple_sprite:
		ripple_sprite.visible = false

	if not _is_inventory_full:
		_attract_nearby_fish(true)
	_state = State.CASTING
	EventBus.fishing_started.emit(self, _current_fish)
	EventBus.fishing_state_changed.emit(&"casting", _tutorial_payload(&"wait"))


func _process(delta: float) -> void:
	if _player == null or not is_instance_valid(_player) or (_player.health and _player.health.is_dead):
		_cleanup_to_idle()
		return

	_bob_phase += delta

	match _state:
		State.CASTING:
			_tick_casting(delta)
		State.WAITING:
			_tick_waiting(delta)
		State.BITING:
			_tick_biting(delta)
		State.REELING:
			_tick_reeling(delta)
		State.RESULT:
			_state_timer -= delta
			if _state_timer <= 0.0:
				_after_result()
		State.DISCOVERY:
			_discovery_elapsed += delta
			_state_timer -= delta
			if _state_timer <= 0.0:
				_close_discovery_and_recast()
		State.RECAST_DELAY:
			_state_timer -= delta
			if _state_timer <= 0.0:
				_start_cast()

	if _state in [State.CASTING, State.WAITING, State.BITING, State.REELING]:
		_redraw_fishing_line()


func _tick_casting(delta: float) -> void:
	_cast_elapsed += delta
	var t := clampf(_cast_elapsed / _cast_duration, 0.0, 1.0)
	if bobber_node:
		var pos := _bobber_start_pos.lerp(_bobber_target_pos, t)
		pos.y += sin(t * PI) * 1.65
		bobber_node.global_position = pos

	if t >= 1.0:
		_play_ripple_pulse(1.3, _bobber_target_pos)
		_state = State.WAITING
		_wait_duration = _compute_wait_duration()
		_state_timer = _wait_duration
		_nibble_timer = randf_range(0.7, 1.4)
		if _is_inventory_full:
			if fish_shadow:
				fish_shadow.visible = false
			_monologue_timer = full_monologue_interval
		else:
			_setup_fish_shadow_approach()
		EventBus.fishing_state_changed.emit(&"waiting", _tutorial_payload(&"wait"))


func _tick_waiting(delta: float) -> void:
	if bobber_node:
		bobber_node.global_position = _bobber_target_pos + Vector3(0.0, sin(_bob_phase * 3.2) * 0.05, 0.0)

	if _in_monologue:
		return

	if _is_inventory_full:
		_monologue_timer -= delta
		if _monologue_timer <= 0.0:
			_trigger_full_monologue()
			return
		_state_timer -= delta
		if _state_timer <= 0.0:
			_enter_biting()
		return

	_nibble_timer -= delta
	if _nibble_timer <= 0.0 and _state_timer > 0.65:
		_nibble_timer = randf_range(0.9, 1.6)
		# Nháy phao nhẹ kiểu cá rỉa mồi + bóng cá nhích tới
		if bobber_node:
			bobber_node.global_position.y -= 0.14
		_shadow_lunge = 1.0
		_play_ripple_pulse(0.95, _bobber_target_pos)

	_shadow_lunge = move_toward(_shadow_lunge, 0.0, delta * 3.0)
	_update_shadow_waiting()

	_state_timer -= delta
	if _state_timer <= 0.0:
		_enter_biting()


func _enter_biting() -> void:
	_state = State.BITING
	_state_timer = _current_fish.get_hook_window()
	_water_fx_timer = 0.0
	if alert_sprite:
		alert_sprite.visible = true
		alert_sprite.scale = Vector3(1.35, 1.35, 1.35)
		var tw := create_tween()
		tw.tween_property(alert_sprite, "scale", Vector3.ONE, 0.18).set_ease(Tween.EASE_OUT)
	_set_splash_active(true, _bobber_target_pos)
	_play_ripple_pulse(1.75, _bobber_target_pos)
	_emit_biting_state()


func _tick_biting(delta: float) -> void:
	if bobber_node:
		var shake := sin(_bob_phase * 38.0) * 0.08
		bobber_node.global_position = _bobber_target_pos + Vector3(shake, -0.22 + absf(shake) * 0.4, 0.0)

	_update_shadow_biting()
	_set_splash_active(true, _bobber_target_pos)
	_water_fx_timer -= delta
	if _water_fx_timer <= 0.0:
		_water_fx_timer = 0.24
		_play_ripple_pulse(1.65, _bobber_target_pos)

	if not _is_tutorial_active():
		_state_timer -= delta
	_emit_biting_state()

	if not _is_tutorial_active() and _state_timer <= 0.0:
		_finish_attempt(false, "Cá tuột mất!")


func _emit_biting_state() -> void:
	var payload := {
		"remaining": maxf(_state_timer, 0.0),
		"duration": _current_fish.get_hook_window(),
		"needle_max": needle_max_deg,
	}
	if _is_tutorial_active():
		payload["tutorial_step"] = &"bite"
	EventBus.fishing_state_changed.emit(&"biting", payload)


func _enter_reeling() -> void:
	_state = State.REELING
	_water_fx_timer = 0.0
	if alert_sprite:
		alert_sprite.visible = false
	_configure_reel()
	_reel.freeze_timer = _is_tutorial_active()
	_reel.start(_current_fish)
	_reel.tap()  # cú giật cần cũng đẩy kim lên luôn
	_play_ripple_pulse(1.6, _bobber_target_pos)
	_emit_reeling_state(&"tap")


func _configure_reel() -> void:
	_reel.needle_max = needle_max_deg
	_reel.tap_impulse = tap_impulse
	_reel.gravity = needle_gravity
	_reel.max_speed = needle_max_speed
	_reel.progress_gain = progress_gain
	_reel.progress_drain = progress_drain
	_reel.zone_min = zone_min_deg
	_reel.zone_max = zone_max_deg
	_reel.transition_time = phase_transition_time


func _tick_reeling(delta: float) -> void:
	var event := _reel.tick(delta)

	var water_pos := _bobber_target_pos
	if bobber_node:
		var pull_t := (float(_reel.phase) + _reel.progress) / float(_reel.phase_count) * 0.45
		var base_pos := _bobber_target_pos.lerp(_bobber_start_pos, pull_t)
		base_pos.y = _bobber_target_pos.y - 0.1
		base_pos.x += sin(_bob_phase * 22.0) * 0.14
		base_pos.z += cos(_bob_phase * 19.0) * 0.10
		bobber_node.global_position = base_pos
		water_pos = Vector3(base_pos.x, _bobber_target_pos.y, base_pos.z)

	_update_shadow_reeling(water_pos)
	_set_splash_active(true, water_pos)
	_water_fx_timer -= delta
	if _water_fx_timer <= 0.0:
		_water_fx_timer = 0.30
		_play_ripple_pulse(1.55, water_pos)

	match event:
		FishingReel.Event.CAUGHT:
			_finish_attempt(true, "")
		FishingReel.Event.TIMED_OUT:
			_finish_attempt(false, "Cá tuột mất!")
		FishingReel.Event.PHASE_CLEARED:
			_play_ripple_pulse(1.9, water_pos)
			_emit_reeling_state(&"phase")
		_:
			_emit_reeling_state(&"")


func _emit_reeling_state(feedback: StringName) -> void:
	var tutorial_step: StringName = &""
	if _is_tutorial_active():
		tutorial_step = &"reel_in_zone" if _reel.is_in_zone() else &"reel"
	EventBus.fishing_state_changed.emit(&"reeling", {
		"needle": _reel.needle,
		"needle_max": needle_max_deg,
		"zone_center": _reel.zone_center,
		"zone_width": _reel.zone_width,
		"in_zone": _reel.is_in_zone(),
		"progress": _reel.progress,
		"phase": _reel.phase,
		"phase_count": _reel.phase_count,
		"transition": _reel.is_transitioning(),
		"warning": not _reel.freeze_timer and _reel.time_left <= time_warning,
		"feedback": feedback,
		"tutorial_step": tutorial_step,
	})


## Chỉ phím F (interact) điều khiển câu cá và chỉ phím Esc (ui_cancel) hủy/thoát.
func _unhandled_input(event: InputEvent) -> void:
	if _state == State.IDLE or _in_monologue or DialogManager.is_running():
		return

	if event.is_action_pressed(&"ui_cancel"):
		get_viewport().set_input_as_handled()
		if _state == State.BITING or _state == State.REELING:
			_cancel_attempt_to_ready()
		else:
			_cleanup_to_idle()
		return

	if _state == State.RESULT or _state == State.RECAST_DELAY:
		return

	if not event.is_action_pressed(&"interact", false):
		return
	get_viewport().set_input_as_handled()

	match _state:
		State.READY:
			_start_cast()
		State.WAITING:
			if _is_tutorial_active():
				EventBus.fishing_state_changed.emit(&"waiting", { "tutorial_step": &"wait_early" })
			else:
				_finish_attempt(false, "Giật sớm quá!")
		State.BITING:
			_enter_reeling()
		State.REELING:
			_reel.tap()
			_emit_reeling_state(&"tap")
		State.DISCOVERY:
			if _discovery_elapsed >= discovery_min_show_time:
				_close_discovery_and_recast()


func _finish_attempt(success: bool, fail_reason: String) -> void:
	var caught_fish := _current_fish
	_attract_nearby_fish(false)
	_pending_discovery = {}
	_last_result_success = success

	if alert_sprite:
		alert_sprite.visible = false
	if _line_imm:
		_line_imm.clear_surfaces()
	_set_splash_active(false, _bobber_target_pos)
	_fade_out_fish_shadow()

	if success and caught_fish != null:
		if _is_tutorial_active():
			WorldState.set_flag(TUTORIAL_DONE_FLAG, true)
		_pending_discovery = _register_discovery(caught_fish)
		var is_new := not _pending_discovery.is_empty()
		# Phát tín hiệu result TRƯỚC inv.add() để HudBinder biết bỏ qua toast "+1" nếu là loài mới.
		EventBus.fishing_state_changed.emit(&"result", {
			"success": true,
			"message": "CÂU ĐƯỢC!",
			"suppress_toast_id": caught_fish.item_id if is_new else &"",
		})
		var inv := ItemInventory.of_player(get_tree())
		if inv:
			inv.add(caught_fish.item_id, 1)
		else:
			push_warning("FishingSpot (%s): không tìm thấy ItemInventory của người chơi" % name)
	else:
		EventBus.fishing_state_changed.emit(&"result", {
			"success": false,
			"message": fail_reason,
		})

	EventBus.fishing_ended.emit(success, caught_fish)
	_state = State.RESULT
	_state_timer = success_result_time if success else fail_result_time


func _after_result() -> void:
	if _last_result_success:
		if not _pending_discovery.is_empty():
			_state = State.DISCOVERY
			_discovery_elapsed = 0.0
			_state_timer = discovery_auto_close
			_set_visuals_active(false)
			EventBus.fishing_state_changed.emit(&"discovery", _pending_discovery)
			_pending_discovery = {}
		else:
			_enter_recast_delay()
	else:
		_enter_ready()


func _close_discovery_and_recast() -> void:
	EventBus.fishing_state_changed.emit(&"discovery_closed", {})
	_enter_recast_delay()


func _enter_recast_delay() -> void:
	_set_visuals_active(false)
	_state = State.RECAST_DELAY
	_state_timer = auto_recast_delay
	EventBus.fishing_state_changed.emit(&"recast_wait", {})


func _cancel_attempt_to_ready() -> void:
	var cancelled_fish := _current_fish
	_attract_nearby_fish(false)
	if alert_sprite:
		alert_sprite.visible = false
	_pending_discovery = {}
	EventBus.fishing_ended.emit(false, cancelled_fish)
	_enter_ready()


func _enter_ready() -> void:
	_set_visuals_active(false)
	_current_fish = null
	_state = State.READY
	EventBus.fishing_state_changed.emit(&"ready", {})


## Ghi nhận loài đã câu (lưu qua WorldState → SaveManager).
## Trả về dữ liệu thẻ "Loài mới" nếu đây là lần đầu, ngược lại trả về {}.
func _register_discovery(fish: FishEntry) -> Dictionary:
	var flag := DISCOVERED_FLAG_PREFIX + String(fish.item_id)
	if WorldState.is_set(flag):
		return {}
	WorldState.set_flag(flag, true)

	var item := ItemDB.get_item(fish.item_id)
	if item == null:
		push_warning("FishingSpot: ItemDB không có vật phẩm '%s'" % fish.item_id)
	return {
		"item_id": fish.item_id,
		"name": item.display_name if item else String(fish.item_id),
		"icon": fish.card_art if fish.card_art else (item.icon if item else null),
		"rarity": int(fish.rarity),
		"rarity_label": fish.get_rarity_label(),
		"stars": fish.get_rarity_stars(),
	}


func _cleanup_to_idle() -> void:
	if _state == State.IDLE:
		return
	var active_fish := _current_fish
	var was_in_attempt := _state in [State.CASTING, State.WAITING, State.BITING, State.REELING]
	_state = State.IDLE
	_pending_discovery = {}
	_last_result_success = false
	_is_inventory_full = false
	_monologue_stage = 0
	_monologue_timer = 0.0
	_in_monologue = false
	_active_monologue_timeline = ""
	if DialogManager.dialog_ended.is_connected(_on_full_monologue_ended):
		DialogManager.dialog_ended.disconnect(_on_full_monologue_ended)
	_attract_nearby_fish(false)
	if alert_sprite:
		alert_sprite.visible = false
	_set_visuals_active(false)
	set_process(false)
	set_process_unhandled_input(false)

	if _player and is_instance_valid(_player):
		if _player.hurt_area and _player.hurt_area.hit_received.is_connected(_on_player_hurt):
			_player.hurt_area.hit_received.disconnect(_on_player_hurt)
		_player.set_controls_enabled(true)
	_player = null
	_current_fish = null

	if interactable:
		interactable.enabled = true
	if was_in_attempt:
		EventBus.fishing_ended.emit(false, active_fish)
	EventBus.fishing_state_changed.emit(&"closed", {})


func _on_player_hurt(_result: DamageResult, _dealt: float) -> void:
	if _state == State.IDLE:
		return
	_cleanup_to_idle()


# =================== Hướng dẫn & Giới hạn túi cá ===================

func _is_tutorial_active() -> bool:
	return not WorldState.is_set(TUTORIAL_DONE_FLAG)


func _tutorial_payload(step: StringName) -> Dictionary:
	if not _is_tutorial_active():
		return {}
	return { "tutorial_step": step }


func _count_fish_in_inventory() -> int:
	if pool == null:
		return 0
	var inv := ItemInventory.of_player(get_tree())
	if inv == null:
		return 0
	var seen: Dictionary = {}
	var total := 0
	for entry in pool.entries:
		if entry == null or entry.item_id == &"" or seen.has(entry.item_id):
			continue
		seen[entry.item_id] = true
		total += inv.amount(entry.item_id)
	return total


func _compute_wait_duration() -> float:
	if _is_tutorial_active():
		_is_inventory_full = false
		return randf_range(min_wait_time, max_wait_time)
	var fish_count := _count_fish_in_inventory()
	if fish_count >= max_inventory_fish:
		_is_inventory_full = true
		return randf_range(full_wait_min, full_wait_max)
	_is_inventory_full = false
	if fish_count >= slow_threshold_2:
		return randf_range(slow_wait_min_2, slow_wait_max_2)
	if fish_count >= slow_threshold_1:
		return randf_range(slow_wait_min_1, slow_wait_max_1)
	return randf_range(min_wait_time, max_wait_time)


func _trigger_full_monologue() -> void:
	if _in_monologue or DialogManager.is_running() or full_monologue_timelines.is_empty():
		return
	var idx := mini(_monologue_stage, full_monologue_timelines.size() - 1)
	var timeline := full_monologue_timelines[idx]
	_monologue_stage += 1
	_in_monologue = true
	_active_monologue_timeline = timeline
	if not DialogManager.dialog_ended.is_connected(_on_full_monologue_ended):
		DialogManager.dialog_ended.connect(_on_full_monologue_ended)
	DialogManager.start(timeline)


func _on_full_monologue_ended(timeline: String) -> void:
	if timeline != _active_monologue_timeline:
		return
	if DialogManager.dialog_ended.is_connected(_on_full_monologue_ended):
		DialogManager.dialog_ended.disconnect(_on_full_monologue_ended)
	_in_monologue = false
	_active_monologue_timeline = ""
	if _state == State.IDLE:
		return
	if _monologue_stage >= full_monologue_timelines.size():
		_cleanup_to_idle()
		return
	# DialogManager._on_timeline_ended() vừa mở khóa điều khiển player — khóa lại để giữ trạng thái câu.
	if _player and is_instance_valid(_player):
		_player.set_controls_enabled(false)
	_monologue_timer = full_monologue_interval


# =================== Hình ảnh & Hỗ trợ ===================

func _set_visuals_active(on: bool) -> void:
	if bobber_node:
		bobber_node.visible = on
	if line_mesh:
		line_mesh.visible = on
	if not on:
		if _line_imm:
			_line_imm.clear_surfaces()
		_set_splash_active(false, _bobber_target_pos)
		if fish_shadow:
			if _shadow_fade_tween:
				_shadow_fade_tween.kill()
				_shadow_fade_tween = null
			fish_shadow.visible = false
		for r in _ripple_pool:
			if is_instance_valid(r):
				r.visible = false


func _get_rod_tip_world() -> Vector3:
	if _player == null or not is_instance_valid(_player):
		return global_position + Vector3(0.0, 1.5, 0.0)
	var to_water := (_bobber_target_pos - _player.global_position)
	to_water.y = 0.0
	var dir := to_water.normalized() if to_water.length_squared() > 0.01 else Vector3.FORWARD
	return _player.global_position + Vector3(0.0, 1.45, 0.0) + dir * 0.95


func _face_player_toward_water() -> void:
	if _player == null or cast_point == null:
		return
	var diff := cast_point.global_position - _player.global_position
	var v2 := Vector2(diff.x, diff.z)
	if v2.length_squared() < 0.001:
		return
	var sector := int(round(v2.angle() / (PI / 4.0))) & 7
	_player.change_direction(BaseCharacter.DIRECTIONS_8[sector])


func _redraw_fishing_line() -> void:
	if _line_imm == null or line_mesh == null or bobber_node == null:
		return
	_line_imm.clear_surfaces()
	var p0 := line_mesh.to_local(_get_rod_tip_world())
	var p2 := line_mesh.to_local(bobber_node.global_position + Vector3(0.0, 0.14, 0.0))
	var sag := 0.35 if _state == State.WAITING else 0.12
	var p1 := (p0 + p2) * 0.5 - Vector3(0.0, sag, 0.0)

	_line_imm.surface_begin(Mesh.PRIMITIVE_LINE_STRIP)
	const SEGMENTS := 12
	for i in range(SEGMENTS + 1):
		var t := float(i) / float(SEGMENTS)
		var q := (1.0 - t) * (1.0 - t) * p0 + 2.0 * (1.0 - t) * t * p1 + t * t * p2
		_line_imm.surface_add_vertex(q)
	_line_imm.surface_end()


func _play_ripple_pulse(target_scale: float, at_pos: Vector3 = Vector3.INF) -> void:
	if _ripple_pool.is_empty():
		return
	var r := _ripple_pool[_ripple_idx % _ripple_pool.size()]
	_ripple_idx += 1
	if not is_instance_valid(r):
		return
	var prev_tw: Tween = _ripple_tweens.get(r)
	if prev_tw:
		prev_tw.kill()

	var pos := _bobber_target_pos if at_pos == Vector3.INF else at_pos
	r.visible = true
	r.global_position = Vector3(pos.x, _bobber_target_pos.y + 0.04, pos.z)
	r.scale = Vector3(0.3, 0.3, 0.3)
	r.modulate.a = 0.92
	var tw := create_tween().set_parallel(true)
	tw.tween_property(r, "scale", Vector3(target_scale, target_scale, target_scale), 0.6).set_ease(Tween.EASE_OUT)
	tw.tween_property(r, "modulate:a", 0.0, 0.6)
	tw.chain().tween_callback(func():
		if is_instance_valid(r):
			r.visible = false
	)
	_ripple_tweens[r] = tw


func _set_splash_active(on: bool, at_pos: Vector3) -> void:
	if splash_particles == null:
		return
	if on:
		splash_particles.global_position = Vector3(at_pos.x, _bobber_target_pos.y + 0.06, at_pos.z)
	splash_particles.emitting = on


## Kích thước bóng cá to dần nhẹ theo độ hiếm: Thường 0.9× / Hiếm 1.15× / Cực hiếm 1.45×.
func _shadow_scale_for(fish: FishEntry) -> float:
	if fish == null:
		return 1.0
	match fish.rarity:
		FishEntry.Rarity.RARE:
			return 1.15
		FishEntry.Rarity.LEGENDARY:
			return 1.45
		_:
			return 0.9


func _setup_fish_shadow_approach() -> void:
	if fish_shadow == null:
		return
	if _shadow_fade_tween:
		_shadow_fade_tween.kill()
		_shadow_fade_tween = null
	_shadow_scale = _shadow_scale_for(_current_fish)
	_shadow_angle = randf_range(0.0, TAU)
	_shadow_lunge = 0.0
	fish_shadow.visible = true
	fish_shadow.scale = Vector3(_shadow_scale, _shadow_scale, _shadow_scale)
	fish_shadow.modulate = Color(0.10, 0.20, 0.26, 0.0)
	fish_shadow.speed_scale = 1.0
	fish_shadow.play(&"swim")
	_update_shadow_waiting()


func _update_shadow_waiting() -> void:
	if fish_shadow == null or not fish_shadow.visible:
		return
	var ratio := 1.0 - clampf(_state_timer / maxf(_wait_duration, 0.01), 0.0, 1.0)
	var dist := lerpf(1.75, 0.42, ease(ratio, 0.7)) - _shadow_lunge * 0.24
	var swirl := _shadow_angle + sin(_bob_phase * 1.6) * 0.35
	var offset := Vector3(cos(swirl) * dist, 0.02, sin(swirl) * dist)
	fish_shadow.global_position = _bobber_target_pos + offset
	# Đầu cá hướng về phía phao kèm lắc đuôi nhẹ
	var to_bob := -offset
	fish_shadow.rotation.y = -atan2(to_bob.z, to_bob.x) + sin(_bob_phase * 6.0) * 0.14
	fish_shadow.modulate.a = lerpf(0.0, 0.62, clampf(ratio * 2.2, 0.0, 1.0))
	fish_shadow.speed_scale = 1.0 + _shadow_lunge * 1.4


func _update_shadow_biting() -> void:
	if fish_shadow == null:
		return
	if not fish_shadow.visible:
		fish_shadow.visible = true
		fish_shadow.play(&"swim")
	var jitter := Vector3(sin(_bob_phase * 26.0) * 0.16, 0.02, cos(_bob_phase * 21.0) * 0.16)
	fish_shadow.global_position = _bobber_target_pos + jitter
	fish_shadow.rotation.y = -_shadow_angle + PI + sin(_bob_phase * 24.0) * 0.68
	var s := _shadow_scale * (1.0 + sin(_bob_phase * 20.0) * 0.06)
	fish_shadow.scale = Vector3(s, s, s)
	fish_shadow.modulate = Color(0.08, 0.18, 0.24, 0.86)
	fish_shadow.speed_scale = 3.2


func _update_shadow_reeling(water_pos: Vector3) -> void:
	if fish_shadow == null:
		return
	if not fish_shadow.visible:
		fish_shadow.visible = true
		fish_shadow.play(&"swim")
	var thrash := Vector3(cos(_bob_phase * 18.0) * 0.22, 0.02, sin(_bob_phase * 16.0) * 0.18)
	fish_shadow.global_position = water_pos + thrash
	var pull_dir := _bobber_start_pos - _bobber_target_pos
	var base_ang := -atan2(pull_dir.z, pull_dir.x) + PI
	fish_shadow.rotation.y = base_ang + sin(_bob_phase * 20.0) * 0.72
	fish_shadow.scale = Vector3(_shadow_scale, _shadow_scale, _shadow_scale)
	fish_shadow.modulate = Color(0.08, 0.18, 0.24, 0.82)
	fish_shadow.speed_scale = 2.8


func _fade_out_fish_shadow() -> void:
	if fish_shadow == null or not fish_shadow.visible:
		return
	if _shadow_fade_tween:
		_shadow_fade_tween.kill()
	_shadow_fade_tween = create_tween().set_parallel(true)
	_shadow_fade_tween.tween_property(fish_shadow, "modulate:a", 0.0, 0.28)
	_shadow_fade_tween.tween_property(fish_shadow, "scale", Vector3(_shadow_scale * 0.65, _shadow_scale * 0.65, _shadow_scale * 0.65), 0.28)
	_shadow_fade_tween.chain().tween_callback(func() -> void:
		if is_instance_valid(fish_shadow):
			fish_shadow.visible = false
	)


func _attract_nearby_fish(active: bool) -> void:
	if not active:
		for c in _attracted_fish:
			if is_instance_valid(c):
				c.set_attract_target(Vector3.ZERO, false)
		_attracted_fish.clear()
		return

	_attracted_fish.clear()
	for node in get_tree().get_nodes_in_group(&"fish_shadow"):
		var critter := node as AmbientCritter
		if critter and critter.global_position.distance_to(_bobber_target_pos) <= attract_radius:
			critter.set_attract_target(_bobber_target_pos, true)
			_attracted_fish.append(critter)
			if _attracted_fish.size() >= 2:
				break
