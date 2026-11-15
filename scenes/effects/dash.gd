# dash_component.gd
class_name DashComponent
extends Node

signal dash_started(direction: Vector3)
signal dash_finished
## Thể lực thay đổi (HUD nghe signal này để vẽ thanh Thể lực).
signal stamina_changed(current: float, max_value: float)
## Bấm dash nhưng không đủ thể lực (HUD nháy đỏ thanh Thể lực).
signal dash_denied

@export var distance := 5.0          # mét
@export var duration := 0.2          # giây
@export var cooldown := 0.6          # tính từ lúc bắt đầu dash, phải > duration
@export var iframe_time := 0.15

@export_group("Stamina")
@export var max_stamina := 100.0
@export var stamina_cost := 30.0             # mỗi lần dash tốn bấy nhiêu
@export var stamina_regen := 30.0            # hồi mỗi giây
@export var regen_delay := 0.5               # chờ bấy nhiêu giây sau khi dash mới bắt đầu hồi

@export_group("Ghost")
@export var sprite: Sprite3D                     # kéo Sprite3D của nhân vật vào đây
@export var ghost_scene: PackedScene = preload("res://scenes/effects/DashGhost.tscn")
@export var ghost_interval := 0.04               # khoảng cách giữa các bóng
@export var ghost_color := Color(0.6, 0.8, 1.0)
@export var ghost_z_offset := 0.02               # mét, càng lớn bóng càng lùi xa camera

@export_group("Dust")
@export var dust_burst: GPUParticles3D
@export var dust_trail: GPUParticles3D           # kéo node DustTrail (con của Player) vào
@export var body: CharacterBody3D                # kéo Player vào, để biết có đang đứng trên đất

@onready var duration_timer: Timer = $Duration
@onready var cooldown_timer: Timer = $Cooldown

var direction := Vector3.ZERO
var _ghost_timer := 0.0
var stamina := 0.0
var _regen_wait := 0.0

func _ready() -> void:
	for t in [duration_timer, cooldown_timer]:
		t.one_shot = true
		t.autostart = false
		t.process_callback = Timer.TIMER_PROCESS_PHYSICS
	duration_timer.timeout.connect(_on_duration_timeout)
	_stop_dust()
	stamina = max_stamina
	stamina_changed.emit.call_deferred(stamina, max_stamina)

func _physics_process(delta: float) -> void:
	_regen_stamina(delta)
	if not is_dashing():
		return
	_ghost_timer -= delta
	if _ghost_timer <= 0.0:
		instance_ghost()
		_ghost_timer = ghost_interval

func can_dash() -> bool:
	return cooldown_timer.is_stopped() and not is_dashing() and has_stamina()

func has_stamina() -> bool:
	return stamina >= stamina_cost

## Gọi khi người chơi bấm dash mà thiếu thể lực.
func notify_denied() -> void:
	dash_denied.emit()

func _regen_stamina(delta: float) -> void:
	if is_dashing() or stamina >= max_stamina:
		return
	if _regen_wait > 0.0:
		_regen_wait -= delta
		return
	stamina = minf(stamina + stamina_regen * delta, max_stamina)
	stamina_changed.emit(stamina, max_stamina)

func restore_stamina(amount: float) -> void:
	stamina = clampf(stamina + amount, 0.0, max_stamina)
	stamina_changed.emit(stamina, max_stamina)

func start_dash(dir: Vector3) -> void:
	direction = dir.normalized()
	duration_timer.start(duration)
	cooldown_timer.start(cooldown)
	stamina = maxf(stamina - stamina_cost, 0.0)
	_regen_wait = regen_delay
	stamina_changed.emit(stamina, max_stamina)
	_ghost_timer = 0.0               # tạo bóng đầu tiên ngay frame đầu
	_start_dust()
	dash_started.emit(direction)

func instance_ghost() -> void:
	if sprite == null or ghost_scene == null:
		return
	var ghost: Sprite3D = ghost_scene.instantiate()
	ghost.texture = sprite.texture
	ghost.hframes = sprite.hframes
	ghost.vframes = sprite.vframes
	ghost.frame = sprite.frame
	ghost.flip_h = sprite.flip_h
	ghost.offset = sprite.offset
	ghost.pixel_size = sprite.pixel_size
	ghost.billboard = sprite.billboard
	var mat := ghost.material_override as ShaderMaterial
	mat.set_shader_parameter("sprite_texture", sprite.texture)
	mat.set_shader_parameter("ghost_color", ghost_color)
	get_tree().current_scene.add_child(ghost)
	ghost.global_transform = sprite.global_transform
	ghost.global_position.z -= ghost_z_offset

func is_dashing() -> bool:
	return not duration_timer.is_stopped()

func get_velocity() -> Vector3:
	return direction * (distance / duration)

func is_invulnerable() -> bool:
	return is_dashing() and (duration - duration_timer.time_left) < iframe_time

## Dừng dash giữa chừng (bị trói, bị đánh trúng…). Vẫn phát dash_finished
## để các hiệu ứng nghe signal này (bụi, âm thanh…) tắt đúng lúc.
func cancel() -> void:
	if is_dashing():
		duration_timer.stop()
		_stop_dust()
		dash_finished.emit()

func _on_duration_timeout() -> void:
	_stop_dust()
	dash_finished.emit()

func _start_dust() -> void:
	if body != null and not body.is_on_floor():
		return                                   # dash trên không thì không có bụi

	if dust_trail:
		dust_trail.restart()
		dust_trail.emitting = true

	if dust_burst:
		var mat := dust_burst.process_material as ParticleProcessMaterial
		mat.direction = -direction + Vector3.UP * 0.5   # bung ngược hướng dash, hơi hất lên
		dust_burst.restart()

func _stop_dust() -> void:
	if dust_trail:
		dust_trail.emitting = false
