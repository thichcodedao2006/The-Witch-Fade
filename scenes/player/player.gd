extends BaseCharacter

@onready var dash: DashComponent = $Dash
@onready var hit_moc: HitArea3D = $Direction/HitAreaMoc
@onready var hit_hoa: HitArea3D = $Direction/HitAreaHoa

func _ready() -> void:
	fsm = FSM.new(self, $States, $States/Idle, true)
	super._ready()

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_J: print("Mộc trúng %d" % hit_moc.hit_once())
			KEY_K: print("Hỏa trúng %d" % hit_hoa.hit_once())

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
