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
	if obj.has_method("has_scripted_move") and obj.has_scripted_move():
		var s_input: Vector2 = obj.get_scripted_move_input()
		obj.face_input(s_input)
		var s_speed: float = obj.get_move_speed() * obj.get_scripted_move_speed_scale()
		obj.velocity.x = s_speed * s_input.x
		obj.velocity.z = s_speed * s_input.y
		if obj.is_on_floor():
			change_state(fsm.states.walk)
		return true
	if not obj.controls_enabled:
		obj.velocity.x = 0.0
		obj.velocity.z = 0.0
		return false
	if obj.is_movement_locked() or (obj.has_method("is_movement_blocked") and obj.is_movement_blocked()):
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

func _ground_move_state() -> FSMState:
	var sprint = fsm.states.get("sprint")
	if sprint == null:
		return fsm.states.walk
	if fsm.current_state == sprint:
		if Input.is_action_pressed("sprint") and not sprint.exhausted:
			return sprint
		return fsm.states.walk
	if sprint.can_enter():
		return sprint
	return fsm.states.walk

## Control dash
## Can only dash when cooldown <= 0 and đủ thể lực
## Bấm dash: kiểm tra hồi chiêu và thể lực. Thể lực bị trừ khi Dash thật sự bắt đầu.
func control_dash(ignore_lock := false) -> bool:
	if not obj.controls_enabled:
		if not (obj.has_method("has_scripted_move") and obj.has_scripted_move()):
			obj.velocity.x = 0.0
			obj.velocity.z = 0.0
		return false
	if not Input.is_action_just_pressed("dash") or (obj.is_movement_locked() and not ignore_lock):
		return false
	if obj.has_method("is_dash_blocked") and obj.is_dash_blocked():
		return false                            # vd. đang cầm cầu lửa HOA-07
	if obj.stamina and not obj.stamina.has(obj.dash.stamina_cost):
		obj.stamina.notify_denied()
		return false
	if not obj.dash.can_dash():
		return false
	change_state(fsm.states.dash)
	return true
