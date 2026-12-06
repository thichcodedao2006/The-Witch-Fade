class_name AmbientCritter
extends Node3D

## Sinh vật môi trường hiền hòa: bướm, chim nhỏ, ếch ven hồ, bóng cá bơi.
## Không tham gia chiến đấu; tự phản ứng nhẹ khi người chơi lại gần.

signal departed(critter: AmbientCritter)

enum Behavior {
	BUTTERFLY,
	BIRD,
	FROG,
	FISH_SHADOW,
}

@export var behavior: Behavior = Behavior.BUTTERFLY
@export var sprite: AnimatedSprite3D
@export var ripple_texture: Texture2D

@export_group("Di chuyển")
@export var wander_radius: float = 4.5
@export var move_speed: float = 1.6
@export var flee_radius: float = 4.0
@export var flee_speed: float = 6.5
@export var hover_min: float = 0.6
@export var hover_max: float = 2.0
@export var color_palette: Array[Color] = []

var home_position: Vector3 = Vector3.ZERO
var preferred_flee_dir: Vector3 = Vector3.ZERO

var _state: StringName = &"idle"
var _phase: float = 0.0
var _timer: float = 0.0
var _target: Vector3 = Vector3.ZERO
var _velocity: Vector3 = Vector3.ZERO
var _hop_start: Vector3 = Vector3.ZERO
var _hop_end: Vector3 = Vector3.ZERO
var _hop_time: float = 0.0
var _hop_duration: float = 0.45
var _hop_height: float = 0.45
var _departing := false
var _player_ref: Node3D = null
var _fish_heading: float = 0.0
var _fish_turn_speed: float = 0.0
var _attract_point: Vector3 = Vector3.ZERO
var _attract_active := false


func _ready() -> void:
	if home_position == Vector3.ZERO:
		home_position = global_position
	_phase = randf() * TAU
	_fish_heading = randf() * TAU

	if sprite and not color_palette.is_empty():
		sprite.modulate = color_palette[randi() % color_palette.size()]

	match behavior:
		Behavior.BUTTERFLY:
			_play(&"fly")
			_pick_butterfly_target()
		Behavior.BIRD:
			_play(&"idle")
			_timer = randf_range(1.2, 3.2)
		Behavior.FROG:
			_play(&"idle")
			_timer = randf_range(2.0, 4.5)
		Behavior.FISH_SHADOW:
			_play(&"swim")
			_timer = randf_range(1.8, 4.0)
			_fish_turn_speed = randf_range(-0.6, 0.6)
			if sprite:
				var s := randf_range(0.75, 1.25)
				sprite.scale = Vector3(s, s, s)


func set_attract_target(world_pos: Vector3, active: bool) -> void:
	_attract_point = world_pos
	_attract_active = active


func _process(delta: float) -> void:
	_phase += delta
	var player := _get_player()
	var dist_to_player := INF
	if player:
		var flat_diff := global_position - player.global_position
		flat_diff.y = 0.0
		dist_to_player = flat_diff.length()

	match behavior:
		Behavior.BUTTERFLY:
			_tick_butterfly(delta, player, dist_to_player)
		Behavior.BIRD:
			_tick_bird(delta, player, dist_to_player)
		Behavior.FROG:
			_tick_frog(delta, player, dist_to_player)
		Behavior.FISH_SHADOW:
			_tick_fish(delta, player, dist_to_player)


# =================== BƯỚM ===================

func _tick_butterfly(delta: float, player: Node3D, dist: float) -> void:
	if player and dist < flee_radius:
		var away := global_position - player.global_position
		away.y = 0.0
		if away.length_squared() < 0.01:
			away = Vector3(cos(_phase), 0.0, sin(_phase))
		else:
			away = away.normalized()
		_target = home_position + away * minf(wander_radius * 1.4, dist + 3.5)
		_target.y = home_position.y + hover_max + 0.9
		if sprite:
			sprite.speed_scale = 1.8
	else:
		if sprite:
			sprite.speed_scale = 1.0
		_timer -= delta
		if _timer <= 0.0 or global_position.distance_to(_target) < 0.4:
			_pick_butterfly_target()

	var desired := (_target - global_position)
	var spd := flee_speed * 0.55 if (player and dist < flee_radius) else move_speed
	if desired.length() > 0.05:
		var step := desired.normalized() * spd * delta
		if step.length() > desired.length():
			global_position = _target
		else:
			global_position += step
		_face_horizontal(desired.x)

	global_position.y += sin(_phase * 5.2) * 0.35 * delta


func _pick_butterfly_target() -> void:
	var angle := randf() * TAU
	var r := randf() * wander_radius
	_target = home_position + Vector3(cos(angle) * r, randf_range(hover_min, hover_max), sin(angle) * r)
	_timer = randf_range(2.0, 4.5)


# =================== CHIM NHỎ ===================

func _tick_bird(delta: float, player: Node3D, dist: float) -> void:
	if _departing:
		global_position += _velocity * delta
		_velocity.y = minf(_velocity.y + 1.8 * delta, 5.2)
		_timer -= delta
		if sprite and _timer < 0.7:
			sprite.modulate.a = clampf(_timer / 0.7, 0.0, 1.0)
		if _timer <= 0.0:
			departed.emit(self)
			queue_free()
		return

	if player and dist < flee_radius:
		_start_bird_flee(player)
		return

	if _state == &"hop":
		_hop_time += delta
		var t := clampf(_hop_time / _hop_duration, 0.0, 1.0)
		var pos := _hop_start.lerp(_hop_end, t)
		pos.y += sin(t * PI) * _hop_height
		global_position = pos
		if t >= 1.0:
			_state = &"idle"
			_timer = randf_range(1.5, 4.0)
	else:
		_timer -= delta
		if _timer <= 0.0:
			var angle := randf() * TAU
			var step_len := randf_range(0.5, 1.3)
			var next_pos := global_position + Vector3(cos(angle) * step_len, 0.0, sin(angle) * step_len)
			if Vector2(next_pos.x - home_position.x, next_pos.z - home_position.z).length() > wander_radius:
				next_pos = home_position + (next_pos - home_position).normalized() * (wander_radius * 0.6)
			next_pos.y = home_position.y
			_hop_start = global_position
			_hop_end = next_pos
			_hop_time = 0.0
			_hop_duration = 0.32
			_hop_height = 0.35
			_face_horizontal(_hop_end.x - _hop_start.x)
			_state = &"hop"


func _start_bird_flee(player: Node3D) -> void:
	_departing = true
	_play(&"fly")
	var away := global_position - player.global_position
	away.y = 0.0
	away = away.normalized() if away.length_squared() > 0.01 else Vector3(1.0, 0.0, 0.0)
	var side := Vector3(-away.z, 0.0, away.x) * randf_range(-0.4, 0.4)
	var horiz := (away + side).normalized()
	_velocity = horiz * flee_speed + Vector3.UP * 3.4
	_face_horizontal(_velocity.x)
	_timer = 2.6


# =================== ẾCH VEN HỒ ===================

func _tick_frog(delta: float, player: Node3D, dist: float) -> void:
	if _departing:
		_hop_time += delta
		var t := clampf(_hop_time / _hop_duration, 0.0, 1.0)
		var pos := _hop_start.lerp(_hop_end, t)
		pos.y += sin(t * PI) * _hop_height
		global_position = pos
		if t >= 1.0:
			_spawn_splash_ring(Vector3(_hop_end.x, _hop_end.y + 0.04, _hop_end.z))
			departed.emit(self)
			queue_free()
		return

	if player and dist < flee_radius:
		_start_frog_dive(player)
		return

	if _state == &"hop":
		_hop_time += delta
		var t := clampf(_hop_time / _hop_duration, 0.0, 1.0)
		var pos := _hop_start.lerp(_hop_end, t)
		pos.y += sin(t * PI) * _hop_height
		global_position = pos
		if t >= 1.0:
			_state = &"idle"
			_play(&"idle")
			_timer = randf_range(2.2, 5.0)
	else:
		_timer -= delta
		if _timer <= 0.0:
			var angle := randf() * TAU
			var dist_hop := randf_range(0.6, 1.4)
			var dest := global_position + Vector3(cos(angle) * dist_hop, 0.0, sin(angle) * dist_hop)
			if Vector2(dest.x - home_position.x, dest.z - home_position.z).length() > wander_radius * 0.7:
				dest = home_position
			dest.y = home_position.y
			_hop_start = global_position
			_hop_end = dest
			_hop_time = 0.0
			_hop_duration = 0.42
			_hop_height = 0.55
			_face_horizontal(_hop_end.x - _hop_start.x)
			_play(&"jump")
			_state = &"hop"


func _start_frog_dive(player: Node3D) -> void:
	_departing = true
	_play(&"jump")
	var dir := preferred_flee_dir
	dir.y = 0.0
	if dir.length_squared() < 0.01:
		dir = global_position - player.global_position
		dir.y = 0.0
	dir = dir.normalized() if dir.length_squared() > 0.01 else Vector3(0.0, 0.0, 1.0)
	_hop_start = global_position
	_hop_end = global_position + dir * 2.8 + Vector3(0.0, -1.1, 0.0)
	_hop_time = 0.0
	_hop_duration = 0.52
	_hop_height = 1.15
	_face_horizontal(dir.x)


# =================== BÓNG CÁ BƠI ===================

func _tick_fish(delta: float, player: Node3D, dist: float) -> void:
	var spd := move_speed

	if _attract_active:
		var to_bobber := _attract_point - global_position
		to_bobber.y = 0.0
		if to_bobber.length() > 0.7:
			var desired_angle := atan2(to_bobber.z, to_bobber.x)
			_fish_heading = lerp_angle(_fish_heading, desired_angle, clampf(delta * 3.2, 0.0, 1.0))
			spd = move_speed * 1.45
		else:
			_fish_heading += 1.4 * delta
			spd = move_speed * 0.45
	elif player and dist < flee_radius:
		var away := global_position - player.global_position
		away.y = 0.0
		if away.length_squared() > 0.01:
			var away_angle := atan2(away.z, away.x)
			_fish_heading = lerp_angle(_fish_heading, away_angle, clampf(delta * 5.0, 0.0, 1.0))
			spd = flee_speed * 0.55
	else:
		_timer -= delta
		if _timer <= 0.0:
			_timer = randf_range(1.6, 3.8)
			_fish_turn_speed = randf_range(-0.85, 0.85)
		_fish_heading += _fish_turn_speed * delta

		# Giữ bóng cá bơi trong phạm vi mặt hồ
		var offset := global_position - home_position
		offset.y = 0.0
		if offset.length() > wander_radius:
			var back_angle := atan2(-offset.z, -offset.x)
			_fish_heading = lerp_angle(_fish_heading, back_angle, clampf(delta * 2.5, 0.0, 1.0))

	var dir := Vector3(cos(_fish_heading), 0.0, sin(_fish_heading))
	global_position += dir * spd * delta
	global_position.y = home_position.y

	if sprite:
		# Sprite nằm ngang theo mặt nước (axis = Y); quay trục Y theo hướng bơi
		rotation.y = -_fish_heading
		sprite.speed_scale = clampf(spd / maxf(move_speed, 0.1), 0.7, 2.2)


# =================== Tiện ích ===================

func _play(anim: StringName) -> void:
	if sprite and sprite.sprite_frames and sprite.sprite_frames.has_animation(anim):
		sprite.play(anim)


func _face_horizontal(dx: float) -> void:
	if sprite and absf(dx) > 0.02:
		sprite.flip_h = dx < 0.0


func _get_player() -> Node3D:
	if _player_ref == null or not is_instance_valid(_player_ref):
		_player_ref = get_tree().get_first_node_in_group(Constants.Groups.PLAYER) as Node3D
	return _player_ref


func _spawn_splash_ring(world_pos: Vector3) -> void:
	if ripple_texture == null:
		return
	var ring := Sprite3D.new()
	ring.texture = ripple_texture
	ring.axis = Vector3.AXIS_Y
	ring.pixel_size = 0.045
	ring.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	ring.render_priority = 22
	ring.modulate = Color(0.88, 0.98, 1.0, 0.85)
	get_tree().current_scene.add_child(ring)
	ring.global_position = world_pos
	ring.scale = Vector3(0.35, 0.35, 0.35)
	var tw := ring.create_tween().set_parallel(true)
	tw.tween_property(ring, "scale", Vector3(1.6, 1.6, 1.6), 0.55).set_ease(Tween.EASE_OUT)
	tw.tween_property(ring, "modulate:a", 0.0, 0.55)
	tw.chain().tween_callback(ring.queue_free)
