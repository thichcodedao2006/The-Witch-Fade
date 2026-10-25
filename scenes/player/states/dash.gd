extends PlayerState

func _enter() -> void:
	# Có giữ hướng thì quay mặt theo hướng dash; đứng yên thì giữ hướng đang nhìn.
	var input := Input.get_vector("left", "right", "up", "down")
	if input.length() > 0.1:
		obj.change_direction(BaseCharacter.direction_from_input(input))

	obj.dash.start_dash(obj.get_dash_direction())
	obj.change_animation("dash")
	obj.gravity_enabled = false

	if not obj.dash.dash_finished.is_connected(_on_dash_finished):
		obj.dash.dash_finished.connect(_on_dash_finished)

func _exit() -> void:
	if obj.dash.dash_finished.is_connected(_on_dash_finished):
		obj.dash.dash_finished.disconnect(_on_dash_finished)
	obj.dash.cancel()            
	obj.set_invulnerable(false)  
	obj.gravity_enabled = true

func _update(delta: float) -> void:
	obj.set_invulnerable(obj.dash.is_invulnerable())

	var v: Vector3 = obj.dash.get_velocity()
	obj.velocity = Vector3(v.x, 0.0, v.z)

func _on_dash_finished() -> void:
	obj.stop_horizontal()
	if not obj.is_on_floor():
		change_state(fsm.states.fall)
	elif not control_moving():    
		change_state(fsm.states.idle)
