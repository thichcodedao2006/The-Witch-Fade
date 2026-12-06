class_name FishingSpot
extends Node3D

## Điểm câu cá ven hồ. Gắn Interactable (bấm E để câu).
## Yêu cầu người chơi sở hữu vật phẩm cần câu (can_cau) trong ItemInventory.
## Cơ chế 2 nhịp:
##   1. Chờ cá cắn câu → hiện "!" & giật phao → bấm E / Space / Chuột trái kịp lúc.
##   2. Thanh kéo nhịp → con trỏ chạy qua vùng sáng, bấm trúng N lần tùy độ hiếm cá.

enum State {
	IDLE,
	CASTING,
	WAITING,
	BITING,
	REELING,
	RESULT,
}

const MAX_MISSES := 2

@export var interactable: Interactable
@export var cast_point: Marker3D
@export var bobber_node: Node3D
@export var bobber_sprite: Sprite3D
@export var alert_sprite: Sprite3D
@export var ripple_sprite: Sprite3D
@export var line_mesh: MeshInstance3D

@export_group("Cấu hình câu cá")
@export var pool: FishingPool
@export var required_rod_id: StringName = &"can_cau"
@export var min_wait_time: float = 1.6
@export var max_wait_time: float = 3.4
@export var attract_radius: float = 14.0

var _state: State = State.IDLE
var _player: PlayerCharacter = null
var _current_fish: FishEntry = null
var _state_timer: float = 0.0
var _nibble_timer: float = 0.0
var _bob_phase: float = 0.0

# Minigame kéo nhịp
var _cursor: float = 0.0
var _cursor_dir: float = 1.0
var _zone_center: float = 0.5
var _zone_width: float = 0.24
var _hits_done: int = 0
var _hits_required: int = 1
var _misses: int = 0

var _bobber_start_pos: Vector3 = Vector3.ZERO
var _bobber_target_pos: Vector3 = Vector3.ZERO
var _cast_elapsed: float = 0.0
var _cast_duration: float = 0.42
var _attracted_fish: Array[AmbientCritter] = []
var _line_imm: ImmediateMesh = null
var _result_msg: String = ""


func _ready() -> void:
	if interactable:
		interactable.interacted.connect(_on_interacted)
	if line_mesh:
		_line_imm = ImmediateMesh.new()
		line_mesh.mesh = _line_imm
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

	_current_fish = pool.roll_fish()
	if _current_fish == null:
		push_warning("FishingSpot (%s): FishingPool không có loài cá nào" % name)
		return

	_begin_fishing(player)


func _begin_fishing(player: PlayerCharacter) -> void:
	_player = player
	_player.set_controls_enabled(false)
	_face_player_toward_water()

	if _player.hurt_area and not _player.hurt_area.hit_received.is_connected(_on_player_hurt):
		_player.hurt_area.hit_received.connect(_on_player_hurt)

	if interactable:
		interactable.enabled = false
		interactable.hide_interact()

	_bobber_start_pos = _get_rod_tip_world()
	_bobber_target_pos = cast_point.global_position if cast_point else (global_position + Vector3(0.0, -0.8, 3.0))
	_cast_elapsed = 0.0
	_bob_phase = 0.0
	_hits_done = 0
	_hits_required = maxi(1, _current_fish.reel_hits_required)
	_misses = 0

	_set_visuals_active(true)
	if bobber_node:
		bobber_node.global_position = _bobber_start_pos
	if alert_sprite:
		alert_sprite.visible = false
	if ripple_sprite:
		ripple_sprite.visible = false

	_attract_nearby_fish(true)
	_state = State.CASTING
	set_process(true)
	set_process_unhandled_input(true)

	EventBus.fishing_started.emit(self, _current_fish)
	EventBus.fishing_state_changed.emit(&"casting", {})


func _process(delta: float) -> void:
	if _player == null or not is_instance_valid(_player) or (_player.health and _player.health.is_dead):
		_finish_fishing(false, "")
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
				_cleanup_to_idle()

	if _state != State.IDLE and _state != State.RESULT:
		_redraw_fishing_line()


func _tick_casting(delta: float) -> void:
	_cast_elapsed += delta
	var t := clampf(_cast_elapsed / _cast_duration, 0.0, 1.0)
	if bobber_node:
		var pos := _bobber_start_pos.lerp(_bobber_target_pos, t)
		pos.y += sin(t * PI) * 1.65
		bobber_node.global_position = pos

	if t >= 1.0:
		_play_ripple_pulse(1.3)
		_state = State.WAITING
		_state_timer = randf_range(min_wait_time, max_wait_time)
		_nibble_timer = randf_range(0.7, 1.4)
		EventBus.fishing_state_changed.emit(&"waiting", {})


func _tick_waiting(delta: float) -> void:
	if bobber_node:
		bobber_node.global_position = _bobber_target_pos + Vector3(0.0, sin(_bob_phase * 3.2) * 0.05, 0.0)

	_nibble_timer -= delta
	if _nibble_timer <= 0.0 and _state_timer > 0.65:
		_nibble_timer = randf_range(0.9, 1.6)
		# Nháy phao nhẹ kiểu cá rỉa mồi
		if bobber_node:
			bobber_node.global_position.y -= 0.14
		_play_ripple_pulse(0.95)

	_state_timer -= delta
	if _state_timer <= 0.0:
		_enter_biting()


func _enter_biting() -> void:
	_state = State.BITING
	_state_timer = _current_fish.bite_window
	if alert_sprite:
		alert_sprite.visible = true
		alert_sprite.scale = Vector3(1.35, 1.35, 1.35)
		var tw := create_tween()
		tw.tween_property(alert_sprite, "scale", Vector3.ONE, 0.18).set_ease(Tween.EASE_OUT)
	_play_ripple_pulse(1.65)
	EventBus.fishing_state_changed.emit(&"biting", {
		"remaining": _state_timer,
		"duration": _current_fish.bite_window,
	})


func _tick_biting(delta: float) -> void:
	if bobber_node:
		var shake := sin(_bob_phase * 38.0) * 0.08
		bobber_node.global_position = _bobber_target_pos + Vector3(shake, -0.22 + absf(shake) * 0.4, 0.0)

	_state_timer -= delta
	EventBus.fishing_state_changed.emit(&"biting", {
		"remaining": maxf(_state_timer, 0.0),
		"duration": _current_fish.bite_window,
	})

	if _state_timer <= 0.0:
		_finish_fishing(false, "Cá đã tuột mất! Hãy bấm nhanh hơn khi thấy dấu !")


func _enter_reeling() -> void:
	_state = State.REELING
	if alert_sprite:
		alert_sprite.visible = false
	_hits_done = 0
	_misses = 0
	_zone_width = clampf(_current_fish.zone_width, 0.08, 0.45)
	_cursor = 0.05 if randf() < 0.5 else 0.95
	_cursor_dir = 1.0 if _cursor < 0.5 else -1.0
	_randomize_target_zone()
	_play_ripple_pulse(1.5)
	_emit_reeling_state("")


func _tick_reeling(delta: float) -> void:
	_cursor += _cursor_dir * _current_fish.cursor_speed * delta
	if _cursor >= 1.0:
		_cursor = 1.0
		_cursor_dir = -1.0
	elif _cursor <= 0.0:
		_cursor = 0.0
		_cursor_dir = 1.0

	if bobber_node:
		var pull_t := float(_hits_done) / float(maxi(1, _hits_required)) * 0.45
		var base_pos := _bobber_target_pos.lerp(_bobber_start_pos, pull_t)
		base_pos.y = _bobber_target_pos.y - 0.1
		base_pos.x += sin(_bob_phase * 22.0) * 0.14
		base_pos.z += cos(_bob_phase * 19.0) * 0.10
		bobber_node.global_position = base_pos

	_emit_reeling_state("")


func _unhandled_input(event: InputEvent) -> void:
	if _state == State.IDLE or _state == State.RESULT:
		return

	if event.is_action_pressed(&"ui_cancel") or event.is_action_pressed(&"skill_cancel"):
		get_viewport().set_input_as_handled()
		_finish_fishing(false, "Đã thu cần câu.")
		return

	var is_action := event.is_action_pressed(&"interact") \
		or event.is_action_pressed(&"dash") \
		or event.is_action_pressed(&"attack")
	if not is_action:
		return

	get_viewport().set_input_as_handled()

	match _state:
		State.WAITING:
			_finish_fishing(false, "Giật cần quá sớm, cá hoảng bơi mất rồi!")
		State.BITING:
			_enter_reeling()
		State.REELING:
			_evaluate_reel_strike()


func _evaluate_reel_strike() -> void:
	var half := _zone_width * 0.5
	var hit := absf(_cursor - _zone_center) <= (half + 0.015)

	if hit:
		_hits_done += 1
		_play_ripple_pulse(1.75)
		if _hits_done >= _hits_required:
			_finish_fishing(true, "")
		else:
			_randomize_target_zone()
			_emit_reeling_state("hit")
	else:
		_misses += 1
		if _misses >= MAX_MISSES:
			_finish_fishing(false, "Đứt nhịp kéo, cá đã vuột mất!")
		else:
			_emit_reeling_state("miss")


func _randomize_target_zone() -> void:
	var margin := _zone_width * 0.5 + 0.09
	_zone_center = randf_range(margin, 1.0 - margin)


func _emit_reeling_state(feedback: String) -> void:
	EventBus.fishing_state_changed.emit(&"reeling", {
		"cursor": _cursor,
		"zone_center": _zone_center,
		"zone_width": _zone_width,
		"hits_done": _hits_done,
		"hits_required": _hits_required,
		"misses": _misses,
		"max_misses": MAX_MISSES,
		"rarity_label": _current_fish.get_rarity_label(),
		"rarity_color": _current_fish.get_rarity_color(),
		"feedback": feedback,
	})


func _finish_fishing(success: bool, fail_reason: String) -> void:
	var caught_fish := _current_fish
	_attract_nearby_fish(false)

	if alert_sprite:
		alert_sprite.visible = false
	if _line_imm:
		_line_imm.clear_surfaces()

	if success and caught_fish != null:
		var inv := ItemInventory.of_player(get_tree())
		if inv:
			inv.add(caught_fish.item_id, 1)
		var item := ItemDB.get_item(caught_fish.item_id)
		var fish_name := item.display_name if item else String(caught_fish.item_id)
		_result_msg = "Câu được %s (%s)!" % [fish_name, caught_fish.get_rarity_label()]
		EventBus.fishing_state_changed.emit(&"result", {
			"success": true,
			"message": _result_msg,
			"rarity_color": caught_fish.get_rarity_color(),
		})
	else:
		_result_msg = fail_reason
		EventBus.fishing_state_changed.emit(&"result", {
			"success": false,
			"message": fail_reason,
		})

	EventBus.fishing_ended.emit(success, caught_fish)
	_state = State.RESULT
	_state_timer = 0.85 if success else 0.7


func _cleanup_to_idle() -> void:
	_state = State.IDLE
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
	EventBus.fishing_state_changed.emit(&"closed", {})


func _on_player_hurt(_result: DamageResult, _dealt: float) -> void:
	if _state != State.IDLE and _state != State.RESULT:
		_finish_fishing(false, "Bị tấn công! Phải buông cần câu.")
		_cleanup_to_idle()


# =================== Hình ảnh & Hỗ trợ ===================

func _set_visuals_active(on: bool) -> void:
	if bobber_node:
		bobber_node.visible = on
	if line_mesh:
		line_mesh.visible = on
	if not on and _line_imm:
		_line_imm.clear_surfaces()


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


func _play_ripple_pulse(target_scale: float) -> void:
	if ripple_sprite == null:
		return
	ripple_sprite.visible = true
	ripple_sprite.global_position = Vector3(_bobber_target_pos.x, _bobber_target_pos.y + 0.04, _bobber_target_pos.z)
	ripple_sprite.scale = Vector3(0.3, 0.3, 0.3)
	ripple_sprite.modulate.a = 0.9
	var tw := create_tween().set_parallel(true)
	tw.tween_property(ripple_sprite, "scale", Vector3(target_scale, target_scale, target_scale), 0.55).set_ease(Tween.EASE_OUT)
	tw.tween_property(ripple_sprite, "modulate:a", 0.0, 0.55)
	tw.chain().tween_callback(func():
		if is_instance_valid(ripple_sprite):
			ripple_sprite.visible = false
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
