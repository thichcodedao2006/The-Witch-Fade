# dash.gd – DashComponent: nhào lộn né đòn
class_name DashComponent
extends Node

signal dash_started(direction: Vector3)
signal dash_finished

## Quãng đường một cú lộn (mét).
@export var distance := 4.5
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

@onready var duration_timer: Timer = $Duration
@onready var cooldown_timer: Timer = $Cooldown

var direction := Vector3.ZERO
var _duration := 0.6


func _ready() -> void:
	for t in [duration_timer, cooldown_timer]:
		t.one_shot = true
		t.autostart = false
		t.process_callback = Timer.TIMER_PROCESS_PHYSICS
	duration_timer.timeout.connect(_on_duration_timeout)

func can_dash() -> bool:
	return cooldown_timer.is_stopped() and not is_dashing()

## Bắt đầu lộn theo dir. length > 0: dùng làm thời gian lộn (độ dài anim).
func start_dash(dir: Vector3, length := -1.0) -> void:
	direction = dir.normalized()
	_duration = length if length > 0.0 else duration
	duration_timer.start(_duration)
	cooldown_timer.start(maxf(cooldown, _duration + 0.05))
	dash_started.emit(direction)

func is_dashing() -> bool:
	return not duration_timer.is_stopped()

## Tiến độ cú lộn 0 → 1.
func get_progress() -> float:
	if not is_dashing() or _duration <= 0.0:
		return 1.0
	return clampf(1.0 - duration_timer.time_left / _duration, 0.0, 1.0)

## Quãng đường p(u) = 1 - (1 - u)^n  →  tốc độ = n·(1 - u)^(n-1) · distance / thời gian.
func get_velocity() -> Vector3:
	if not is_dashing():
		return Vector3.ZERO
	var u := get_progress()
	var k := ease_power * pow(1.0 - u, ease_power - 1.0)
	return direction * (distance / _duration) * k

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
