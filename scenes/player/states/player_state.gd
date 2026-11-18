class_name PlayerState
extends FSMState

func _enter() -> void:
	pass

func _exit() -> void:
	pass

func _update(delta: float) -> void:
	pass

func _player() -> PlayerCharacter:
	return obj as PlayerCharacter

#Control moving and changing state to run
#Return true if moving
func control_moving() -> bool:
	if not obj.controls_enabled:
		obj.velocity.x = 0.0
		obj.velocity.z = 0.0
		return false
	if obj.is_movement_locked():
		obj.stop_horizontal()
		return false
	var input: Vector2 = Input.get_vector("left", "right", "up", "down")
	if input.length() <= 0.1:
		obj.stop_horizontal()
		return false
	obj.face_input(input)
	var speed: float = obj.get_move_speed()
	obj.velocity.x = speed * input.x
	obj.velocity.z = speed * input.y
	if obj.is_on_floor():
		change_state(_ground_move_state())
	return true

## Run hoặc Sprint tùy phím. Chưa có node Sprint thì luôn là Run.
func _ground_move_state() -> FSMState:
	if Input.is_action_pressed("sprint") and fsm.states.has("sprint"):
		return fsm.states.sprint
	return fsm.states.walk

## Control dash
## Can only dash when cooldown <= 0 and đủ thể lực
func control_dash() -> bool:
	if not obj.controls_enabled:
		obj.velocity.x = 0.0
		obj.velocity.z = 0.0
		return false
	if not Input.is_action_just_pressed("dash") or obj.is_movement_locked():
		return false
	if obj.dash.can_dash():
		change_state(fsm.states.dash)
		return true
	if not obj.dash.has_stamina():
		obj.dash.notify_denied()
	return false
