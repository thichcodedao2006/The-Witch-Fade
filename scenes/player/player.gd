extends BaseCharacter

@onready var dash: DashComponent = $Dash
@onready var hit_moc: HitArea3D = $Direction/HitAreaMoc
@onready var hit_hoa: HitArea3D = $Direction/HitAreaHoa
@onready var hurt_area: HurtArea3D = $Direction/HurtArea3D
@onready var hit_flash: HitFlash = get_node_or_null("HitFlash")
@onready var skill_caster: SkillCaster = get_node_or_null("SkillCaster")

func _ready() -> void:
	fsm = FSM.new(self, $States, $States/Idle, true)
	super._ready()
	hurt_area.hit_received.connect(_on_hit_received)

func can_use_skills() -> bool:
	return super.can_use_skills() and not _is_dashing()

func _is_dashing() -> bool:
	return fsm != null and fsm.current_state != null and fsm.current_state == fsm.states.get("dash")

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

func _on_hit_received(result: DamageResult, _dealt: float) -> void:
	if health and health.is_dead:
		return
	if hit_flash:
		hit_flash.flash()
	var kb := result.packet.knockback
	kb.y = 0.0
	if kb.length() > 0.01 and fsm.states.has("hurt"):
		velocity.x = kb.x
		velocity.z = kb.z
		fsm.change_state(fsm.states.hurt)
