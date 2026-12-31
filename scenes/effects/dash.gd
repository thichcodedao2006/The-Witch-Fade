# dash.gd – DashComponent: nhào lộn né đòn
class_name DashComponent
extends Node

signal dash_started(direction: Vector3)
signal dash_finished

## Quãng đường một cú lộn (mét).
@export var distance := 5.5
## Thời gian lộn mặc định. State Dash truyền độ dài anim dash_roll vào để khớp anim.
@export var duration := 0.6
## Hồi chiêu tính từ lúc bắt đầu lộn. Luôn tối thiểu = thời gian lộn + 0.05 s.
@export var cooldown := 0.85
## Thời gian bất tử tính từ đầu cú lộn (giây).
@export var iframe_time := 0.35
## Độ gắt của tốc độ: 1 = đều; > 1 = lao nhanh lúc đầu, chậm dần lúc đứng dậy.
@export_range(1.0, 4.0, 0.1) var ease_power := 1.8
## Qua tỉ lệ này của cú lộn, giữ phím hướng là bỏ phần đứng dậy để đi tiếp.
@export_range(0.0, 1.0, 0.05) var cancel_after := 0.8

@export_group("Stamina")
@export var stamina_cost := 30.0             # mỗi lần lộn tốn bấy nhiêu

@export_group("Xuyên địch")
## Lớp vật lý Player bỏ qua trong lúc lộn (layer 4 "enemy"). Để trống = không xuyên.
## Chỉ tắt bit trong collision_MASK của Player, không đụng collision_layer → Area3D
## (vùng nhạc, trigger cutscene, tầm phát hiện của quái…) vẫn thấy Player bình thường.
@export_flags_3d_physics var pass_through_mask := 8
## Hết lộn mà còn chồng lên quái: đẩy Player ra (m/s) cho tới khi tách hẳn rồi mới bật lại va chạm.
@export var unstuck_speed := 6.0
## Quá thời gian này vẫn chưa tách được (kẹt giữa tường và quái…) thì bật lại luôn.
@export var unstuck_timeout := 1.0

@onready var duration_timer: Timer = $Duration
@onready var cooldown_timer: Timer = $Cooldown

var direction := Vector3.ZERO
var _duration := 0.6

var _body: CharacterBody3D
var _shape: CollisionShape3D
var _ghost := false                          # đang tắt va chạm với quái
var _unstuck_t := 0.0


func _ready() -> void:
	for t in [duration_timer, cooldown_timer]:
		t.one_shot = true
		t.autostart = false
		t.process_callback = Timer.TIMER_PROCESS_PHYSICS
	duration_timer.timeout.connect(_on_duration_timeout)
	_body = get_parent() as CharacterBody3D
	if _body:
		for c in _body.get_children():
			if c is CollisionShape3D:
				_shape = c
				break
	dash_finished.connect(_end_ghost)
	set_physics_process(false)

func can_dash() -> bool:
	return cooldown_timer.is_stopped() and not is_dashing()

## Bắt đầu lộn theo dir. length > 0: dùng làm thời gian lộn (độ dài anim).
func start_dash(dir: Vector3, length := -1.0) -> void:
	direction = dir.normalized()
	_duration = length if length > 0.0 else duration
	duration_timer.start(_duration)
	cooldown_timer.start(maxf(cooldown, _duration + 0.05))
	_begin_ghost()
	dash_started.emit(direction)

func is_dashing() -> bool:
	return not duration_timer.is_stopped()

## Tiến độ cú lộn 0 → 1.
func get_progress() -> float:
	if not is_dashing() or _duration <= 0.0:
		return 1.0
	return clampf(1.0 - duration_timer.time_left / _duration, 0.0, 1.0)

## Quãng đường p(u) = 1 - (1 - u)^n  →  tốc độ = n·(1 - u)^(n-1) · distance / thời gian.
## Điện thoại chỉ tính 30 bước vật lý mỗi giây: lấy trung bình tốc độ ở từng mốc 1/60 giây nằm trong bước đó, để né xa đúng
## bằng máy tính. Ở 60 bước thì chỉ có một mốc, tức là tốc độ hiện tại.
func get_velocity() -> Vector3:
	if not is_dashing():
		return Vector3.ZERO
	var u := get_progress()
	var marks := maxi(1, roundi(60.0 / Engine.physics_ticks_per_second))
	var k := 0.0
	for i in marks:
		k += ease_power * pow(maxf(0.0, 1.0 - u - i / (60.0 * _duration)), ease_power - 1.0)
	return direction * (distance / _duration) * (k / marks)

## Đã qua phần lộn chính, được hủy phần đứng dậy.
func can_cancel() -> bool:
	return is_dashing() and get_progress() >= cancel_after

func is_invulnerable() -> bool:
	return is_dashing() and (_duration - duration_timer.time_left) < iframe_time

## Dừng lộn giữa chừng (bị trói, chết, hủy phần đứng dậy…). Vẫn phát dash_finished.
func cancel() -> void:
	if is_dashing():
		duration_timer.stop()
		dash_finished.emit()

func _on_duration_timeout() -> void:
	dash_finished.emit()

# =================== Xuyên qua quái ===================

func _begin_ghost() -> void:
	if _body == null or pass_through_mask == 0:
		return
	_body.collision_mask &= ~pass_through_mask
	_ghost = true
	set_physics_process(false)               # trong lúc lộn: cứ xuyên, chưa cần kiểm tra

## Hết lộn (hoặc bị huỷ): KHÔNG bật lại va chạm ngay, chờ tách khỏi quái ở _physics_process.
func _end_ghost() -> void:
	if not _ghost:
		return
	_unstuck_t = 0.0
	set_physics_process(true)

func _restore_collision() -> void:
	if _body:
		_body.collision_mask |= pass_through_mask
	_ghost = false
	set_physics_process(false)

func _physics_process(delta: float) -> void:
	if not _ghost or _body == null or not _body.is_inside_tree():
		_restore_collision()
		return
	var push: Variant = _overlap_push()
	if push == null or _unstuck_t >= unstuck_timeout:
		_restore_collision()
		return
	_unstuck_t += delta
	# Mask lúc này không có lớp quái → chỉ tường / địa hình chặn cú đẩy.
	_body.move_and_collide((push as Vector3) * unstuck_speed * delta)

## Hướng ngang để đẩy Player ra khỏi các quái đang chồng lên. null = không chồng.
func _overlap_push() -> Variant:
	if _shape == null or _shape.shape == null:
		return null
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = _shape.shape
	q.transform = _shape.global_transform
	q.collision_mask = pass_through_mask
	q.exclude = [_body.get_rid()]
	var hits := _body.get_world_3d().direct_space_state.intersect_shape(q, 8)
	if hits.is_empty():
		return null
	var away := Vector3.ZERO
	for h in hits:
		var c := h.get("collider") as Node3D
		if c == null:
			continue
		var d := _body.global_position - c.global_position
		d.y = 0.0
		# Trùng tâm: đi tiếp theo hướng vừa lộn.
		away += d.normalized() if d.length() > 0.05 else direction
	away.y = 0.0
	if away.length() < 0.01:
		away = direction if direction != Vector3.ZERO else Vector3.FORWARD
	return away.normalized()
