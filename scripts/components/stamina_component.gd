class_name StaminaComponent
extends Node

## Thể lực: dash (trừ một lần), sprint (trừ liên tục); sau này có thể thêm leo, bơi…
## Tự hồi sau regen_delay giây kể từ lần trừ cuối.

signal stamina_changed(current: float, max_value: float)
## Muốn dùng thể lực nhưng không đủ (HUD nháy đỏ thanh Thể lực).
signal denied

@export var max_stamina := 100.0:
	set = set_max_stamina
@export var regen_per_second := 30.0
## Chờ bấy nhiêu giây sau lần trừ cuối mới bắt đầu hồi.
@export var regen_delay := 0.5

var current := 0.0
var regen_enabled := true
var _regen_wait := 0.0

func _ready() -> void:
	current = max_stamina
	stamina_changed.emit.call_deferred(current, max_stamina)

func _physics_process(delta: float) -> void:
	if _regen_wait > 0.0:
		_regen_wait -= delta
		return
	if regen_enabled and current < max_stamina:
		_set_current(current + regen_per_second * delta)

func has(amount: float) -> bool:
	return current >= amount

## Trừ một lần (dash). Thiếu thì không trừ gì, trả về false.
func spend(amount: float) -> bool:
	if amount <= 0.0:
		return true
	if current < amount:
		return false
	_set_current(current - amount)
	_regen_wait = regen_delay
	return true

## Trừ liên tục (sprint): trừ tới 0 thì dừng. Trả về false khi đã cạn.
func drain(amount: float) -> bool:
	_set_current(current - amount)
	_regen_wait = regen_delay
	return current > 0.0

func restore(amount: float) -> void:
	if amount > 0.0:
		_set_current(current + amount)

func notify_denied() -> void:
	denied.emit()

func set_max_stamina(value: float) -> void:
	max_stamina = maxf(value, 0.0)
	if is_inside_tree():
		current = minf(current, max_stamina)
		stamina_changed.emit(current, max_stamina)

func get_ratio() -> float:
	return current / max_stamina if max_stamina > 0.0 else 0.0

func _set_current(value: float) -> void:
	value = clampf(value, 0.0, max_stamina)
	# So sánh chính xác: is_equal_approx coi 1e-13 bằng 0 và chặn mất bước chốt về 0,
	# khiến thể lực kẹt ở số dương cực nhỏ và sprint không bao giờ cạn.
	if value == current:
		return
	current = value
	stamina_changed.emit(current, max_stamina)
