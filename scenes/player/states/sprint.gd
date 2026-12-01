extends PlayerState

## Thể lực tiêu hao mỗi giây.
@export var stamina_per_second := 10.0
## Thể lực tối thiểu để bắt đầu sprint.
@export var min_stamina_to_start := 15.0

## Đã cạn thể lực hoặc bị từ chối sprint.
## Phải nhả Shift mới được sprint lại.
var exhausted := false


func _enter() -> void:
	# Không cho sprint nếu đã bị khóa.
	if exhausted:
		change_state(fsm.states.walk)
		return
	exhausted = false
	obj.set_sprinting(true)
	obj.change_animation("sprint")


func _update(delta: float) -> void:
	if not Input.is_action_pressed("sprint"):
		obj.set_sprinting(false)
		exhausted = false
		change_state(fsm.states.walk)
		return
	if exhausted:
		obj.set_sprinting(false)
		change_state(fsm.states.walk)
		return
	if obj.stamina:
		if not obj.stamina.drain(stamina_per_second * delta):
			_exhaust()
			return
	if control_dash():
		return
	if not control_moving():
		obj.set_sprinting(false)
		change_state(fsm.states.idle)
		return
	if not obj.is_on_floor():
		obj.set_sprinting(false)
		change_state(fsm.states.fall)


func can_enter() -> bool:
	if not Input.is_action_pressed("sprint"):
		exhausted = false
		return false
	if exhausted:
		return false
	if obj.stamina and not obj.stamina.has(min_stamina_to_start):
		_deny()
		return false
	return true


func _exhaust() -> void:
	print("[Sprint] Hết thể lực -> Walk")
	exhausted = true
	obj.set_sprinting(false)
	if obj.stamina:
		obj.stamina.notify_denied()
	change_state(fsm.states.walk)


func _deny() -> void:
	exhausted = true
	if obj.stamina:
		obj.stamina.notify_denied()
