extends BaseCharacter
class_name PlayerCharacter

## Thời gian bất tử sau khi trúng đòn (giây). Dài hơn state Hurt để quái áp sát không đánh liên tục.
@export var hurt_invulnerable_time := 0.8
## Nhịp nhấp nháy khi bất tử (giây).
@export var blink_interval := 0.08
@export var diagonal_release_grace := 0.08

@onready var dash: DashComponent = $Dash
@onready var hit_moc: HitArea3D = $Direction/HitAreaMoc
@onready var hit_hoa: HitArea3D = $Direction/HitAreaHoa
@onready var hurt_area: HurtArea3D = $Direction/HurtArea3D
@onready var hit_flash: HitFlash = get_node_or_null("HitFlash")
@onready var skill_caster: SkillCaster = get_node_or_null("SkillCaster")


var _blinking := false
var _invulnerable_until := 0.0
var _invulnerable_running := false
var controls_enabled := true
var _diag_left_at := -1.0

func _ready() -> void:
	fsm = FSM.new(self, $States, $States/Idle, true)
	super._ready()
	hurt_area.hit_received.connect(_on_hit_received)
	health.died.connect(_on_died)
	if skill_caster:
		skill_caster.skill_cast.connect(_on_skill_cast)
		
func _on_skill_cast(data: SkillData, _level: int) -> void:
	var cast: FSMState = fsm.states.get("cast")
	if cast == null or data.cast_anim == &"" or (health and health.is_dead):
		return
	cast.begin(data)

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
	start_invulnerable(hurt_invulnerable_time)
	var kb := result.packet.knockback
	kb.y = 0.0
	if kb.length() > 0.01 and fsm.states.has("hurt"):
		velocity.x = kb.x
		velocity.z = kb.z
		fsm.change_state(fsm.states.hurt)
		
## Bất tử trong seconds giây. Gọi chồng nhau thì giữ tới mốc muộn nhất.
## Sprite nhấp nháy (ẩn / hiện) trong lúc bất tử, luôn hiện lại khi hết.
func start_invulnerable(seconds: float) -> void:
	_invulnerable_until = maxf(_invulnerable_until, _now() + seconds)
	set_invulnerable(true)
	if _invulnerable_running:
		return                                  # vòng lặp đang chạy sẽ tự kéo dài tới mốc mới
	_invulnerable_running = true

	var sprite := $Sprite3D as Node3D
	var next_blink := 0.0
	while _now() < _invulnerable_until:
		if _now() >= next_blink:
			sprite.visible = not sprite.visible
			next_blink = _now() + blink_interval
		await get_tree().process_frame
		if not is_instance_valid(self):
			return

	sprite.visible = true
	set_invulnerable(false)
	_invulnerable_running = false

func is_invulnerable() -> bool:
	return _now() < _invulnerable_until

func _now() -> float:
	return Time.get_ticks_msec() / 1000.0
		
## Nhấp nháy sprite tới khi hết bất tử. Đang nhấp nháy thì không tạo thêm vòng lặp.
func _blink() -> void:
	if _blinking:
		return
	_blinking = true
	var sprite := $Sprite3D as Node3D
	while is_invulnerable():
		sprite.visible = not sprite.visible
		await get_tree().create_timer(0.08, false).timeout
		if not is_instance_valid(self):
			return
	sprite.visible = true
	_blinking = false

## Bật / tắt điều khiển (hội thoại, cutscene, menu).
func set_controls_enabled(on: bool) -> void:
	controls_enabled = on
	if skill_caster:
		skill_caster.input_enabled = on
		if not on:
			skill_caster.cancel_aim()
	var interactor := get_node_or_null("Interactor") as Interactor
	if interactor:
		interactor.set_process_unhandled_input(on)
	if not on:
		velocity.x = 0.0
		velocity.z = 0.0
		
## Quay mặt theo input, có xử lý thả phím chéo.
func face_input(input: Vector2) -> void:
	var dir := BaseCharacter.direction_from_input(input, use_8_directions)
	if DIAGONAL_FALLBACK.has(direction) and not DIAGONAL_FALLBACK.has(dir):
		if _diag_left_at < 0.0:
			_diag_left_at = _now()
		if _now() - _diag_left_at < diagonal_release_grace:
			return
	_diag_left_at = -1.0
	change_direction(dir)
