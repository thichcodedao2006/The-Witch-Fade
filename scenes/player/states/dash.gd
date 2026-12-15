extends PlayerState

## Animation nhào lộn (tên gốc, hướng tự ghép: dash_roll_down, dash_roll_left…).
@export var roll_anim := "dash_roll"

func _enter() -> void:
	if obj.stamina:
		obj.stamina.spend(obj.dash.stamina_cost)
	# Có giữ hướng thì quay mặt theo hướng lộn; đứng yên thì lộn về hướng đang nhìn.
	var input := Input.get_vector("left", "right", "up", "down")
	if input.length() > 0.1:
		obj.change_direction(BaseCharacter.direction_from_input(input))

	var length: float = obj.get_animation_length(roll_anim)
	obj.dash.start_dash(obj.get_dash_direction(), length)
	obj.change_animation(roll_anim)
	obj.gravity_enabled = false
	AudioManager.play_at(&"player_dash", obj.global_position)

	# Bất tử nhưng không nhấp nháy (nhấp nháy để dành cho lúc trúng đòn).
	obj.start_invulnerable(obj.dash.iframe_time, false)

	if not obj.dash.dash_finished.is_connected(_on_dash_finished):
		obj.dash.dash_finished.connect(_on_dash_finished)

func _exit() -> void:
	if obj.dash.dash_finished.is_connected(_on_dash_finished):
		obj.dash.dash_finished.disconnect(_on_dash_finished)
	obj.dash.cancel()
	obj.gravity_enabled = true

func _update(_delta: float) -> void:
	# Phần đứng dậy cuối cú lộn: giữ hướng thì đi luôn, không phải chờ hết anim.
	if obj.dash.can_cancel() \
			and Input.get_vector("left", "right", "up", "down").length() > 0.1:
		obj.dash.cancel()
		return
	var v: Vector3 = obj.dash.get_velocity()
	obj.velocity = Vector3(v.x, 0.0, v.z)

func _on_dash_finished() -> void:
	obj.stop_horizontal()
	if not obj.is_on_floor():
		change_state(fsm.states.fall)
	elif not control_moving():
		change_state(fsm.states.idle)
