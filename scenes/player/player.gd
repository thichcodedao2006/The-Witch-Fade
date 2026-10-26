extends BaseCharacter

@onready var dash: DashComponent = $Dash

func _ready() -> void:
	fsm = FSM.new(self, $States, $States/Idle, true)
	super._ready()

func set_invulnerable(value: bool) -> void:
	$Direction/HurtArea3D.set_deferred("monitorable", not value)


func get_dash_direction() -> Vector3:
	var input := Input.get_vector("left", "right", "up", "down")
	if input.length() > 0.1:
		return Vector3(input.x, 0.0, input.y).normalized()
	return forward()
	
func _on_died() -> void:
	if fsm.states.has("dead"):
		fsm.change_state(fsm.states.dead)
