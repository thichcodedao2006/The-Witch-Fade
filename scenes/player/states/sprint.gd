extends PlayerState

## Chạy nhanh: trên mặt đất, giữ phím "sprint", tốn thể lực mỗi giây.
## Thả phím sprint thì control_moving() tự chuyển về Walk.
## Cạn thể lực: về Walk NGAY dù vẫn giữ Shift. Phải thả Shift rồi bấm lại mới sprint tiếp.

## Thể lực tiêu hao mỗi giây.
@export var stamina_per_second := 10.0
## Cần tối thiểu bấy nhiêu thể lực mới bắt đầu sprint được.
@export var min_stamina_to_start := 15.0

## true: đã cạn (hoặc bị từ chối) và người chơi chưa thả phím sprint.
var exhausted := false

func _enter() -> void:
	obj.set_sprinting(true)
	obj.change_animation("sprint")

func _update(delta: float) -> void:
	# Kiểm tra thể lực TRƯỚC mọi thứ khác
	if obj.stamina and not obj.stamina.drain(stamina_per_second * delta):
		_exhaust()
		return
	if control_dash():
		return
	if not control_moving():
		change_state(fsm.states.idle)
		return
	if not obj.is_on_floor():
		change_state(fsm.states.fall)

## Có được vào Sprint không. Gọi mỗi frame từ PlayerState._ground_move_state().
func can_enter() -> bool:
	if not Input.is_action_pressed("sprint"):
		exhausted = false                     # đã thả phím: cho phép lần bấm sau
		return false
	if exhausted:
		return false
	if obj.stamina and not obj.stamina.has(min_stamina_to_start):
		_deny()
		return false
	return true

func _exhaust() -> void:
	print("[Sprint] cạn thể lực → Walk")    # xóa sau khi test xong
	_deny()
	change_state(fsm.states.walk)

func _deny() -> void:
	exhausted = true
	if obj.stamina:
		obj.stamina.notify_denied()
