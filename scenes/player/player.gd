extends BaseCharacter
class_name PlayerCharacter

const LEVEL_UP_VFX := preload("res://scenes/effects/level_up_vfx.tscn")

## Thời gian bất tử sau khi trúng đòn (giây). Dài hơn state Hurt để quái áp sát không đánh liên tục.
@export var hurt_invulnerable_time := 0.8
## Nhịp nhấp nháy khi bất tử (giây).
@export var blink_interval := 0.08
@export var diagonal_release_grace := 0.08

@onready var dash: DashComponent = $Dash
@onready var hurt_area: HurtArea3D = $Direction/HurtArea3D
@onready var hit_flash: HitFlash = get_node_or_null("HitFlash")
@onready var skill_caster: SkillCaster = get_node_or_null("SkillCaster")
@onready var experience: ExperienceComponent = get_node_or_null("ExperienceComponent")

var _blinking := false
var _invulnerable_until := 0.0
var _invulnerable_running := false
## Mốc hết nhấp nháy (giây thật). Bất tử khi lộn không nhấp nháy, trúng đòn thì có.
var _blink_until := 0.0
var controls_enabled := true
## Khóa hướng mặt: đi lại không quay mặt (skill vận như Phóng Hỏa bật trong lúc phun).
var facing_locked := false
var _diag_left_at := -1.0
var _scripted_move_input := Vector2.ZERO
var _scripted_move_speed_scale := 0.72
var _last_dash_end := -1000.0
## Ai đang chặn dùng skill / đòn nền: nguồn → mốc hết hạn (giây thật, INF = tới khi gỡ).
## Vd. HOA-07: cầm cầu lửa thì chặn, ném xong kiệt sức chặn thêm vài giây.
var _skill_blocks: Dictionary = {}
## Ai đang chặn lướt (nguồn → true).
var _dash_blocks: Dictionary = {}
## Vững (đứng trong Bãi Gai…): tụ lực tối thượng không bị ngắt khi trúng đòn. Nguồn → true.
var _steady_sources: Dictionary = {}

func _ready() -> void:
	fsm = FSM.new(self, $States, $States/Idle, true)
	super._ready()
	hurt_area.hit_received.connect(_on_hit_received)
	health.died.connect(_on_died)
	if skill_caster:
		skill_caster.skill_cast.connect(_on_skill_cast)
	if experience:
		experience.leveled_up.connect(_on_leveled_up)
	dash.dash_finished.connect(func(): _last_dash_end = _now())

func _on_leveled_up(_level: int, _points: int) -> void:
	var vfx := LEVEL_UP_VFX.instantiate() as Node3D
	add_child(vfx)
		
func _on_skill_cast(data: SkillData, _level: int) -> void:
	if health and health.is_dead:
		return
	var inst := skill_caster.get_instance(data.id) if skill_caster else null
	var anim: StringName = inst.get_cast_anim() if inst else data.cast_anim
	if anim == &"":
		return
	if inst and not inst.roots_caster():
		# Vừa đi vừa đánh: không vào Cast, mặt giữ theo hướng bắn trong lúc animation chạy.
		play_overlay_animation(String(anim), get_animation_length(String(anim)))
		return
	var cast: FSMState = fsm.states.get("cast")
	if cast:
		cast.begin_anim(anim)

func can_use_skills() -> bool:
	return super.can_use_skills() and not _is_dashing() and not is_skill_blocked()

## Chặn dùng skill và đòn nền. seconds < 0: chặn tới khi gọi unblock_skills(source).
func block_skills(source: StringName, seconds := -1.0) -> void:
	_skill_blocks[source] = INF if seconds < 0.0 else _now() + seconds

func unblock_skills(source: StringName) -> void:
	_skill_blocks.erase(source)

func is_skill_blocked() -> bool:
	var now := _now()
	for k in _skill_blocks.keys():
		if _skill_blocks[k] > now:
			return true
		_skill_blocks.erase(k)                   # hết hạn thì tự gỡ
	return false

## Chặn / mở lướt theo nguồn.
func block_dash(source: StringName, on: bool) -> void:
	if on:
		_dash_blocks[source] = true
	else:
		_dash_blocks.erase(source)

func is_dash_blocked() -> bool:
	return not _dash_blocks.is_empty()
	
## Bật / tắt Vững theo nguồn (vd. &"moc04:steady").
func set_steady(source: StringName, on: bool) -> void:
	if on:
		_steady_sources[source] = true
	else:
		_steady_sources.erase(source)

func is_steady() -> bool:
	return not _steady_sources.is_empty()

## Số giây kể từ lần lướt gần nhất kết thúc (Xung Lửa dùng).
func seconds_since_dash() -> float:
	return _now() - _last_dash_end

## Animation phủ chỉ chạy khi đứng / đi / chạy.
func _can_show_overlay() -> bool:
	if fsm == null or fsm.current_state == null:
		return false
	var s := fsm.current_state
	return s == fsm.states.get("idle") or s == fsm.states.get("walk") \
		or s == fsm.states.get("sprint")

func _is_dashing() -> bool:
	return fsm != null and fsm.current_state != null and fsm.current_state == fsm.states.get("dash")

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
## blink = true: sprite nhấp nháy (trúng đòn). false: bất tử lặng lẽ (nhào lộn).
func start_invulnerable(seconds: float, blink := true) -> void:
	var now := _now()
	_invulnerable_until = maxf(_invulnerable_until, now + seconds)
	if blink:
		_blink_until = maxf(_blink_until, now + seconds)
	set_invulnerable(true)
	if _invulnerable_running:
		return                                  # vòng lặp đang chạy sẽ tự kéo dài tới mốc mới
	_invulnerable_running = true

	var sprite := $Sprite3D as Node3D
	var next_blink := 0.0
	while _now() < _invulnerable_until:
		if _now() < _blink_until:
			if _now() >= next_blink:
				sprite.visible = not sprite.visible
				next_blink = _now() + blink_interval
		elif not sprite.visible:
			sprite.visible = true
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
		_scripted_move_input = Vector2.ZERO
		velocity.x = 0.0
		velocity.z = 0.0

## Kiểm tra nhân vật có đang bước tự động trong cutscene chuyển cảnh hay không.
func has_scripted_move() -> bool:
	return _scripted_move_input.length_squared() > 0.0001

func get_scripted_move_input() -> Vector2:
	return _scripted_move_input

func get_scripted_move_speed_scale() -> float:
	return _scripted_move_speed_scale

## Dừng bước tự động và trả về trạng thái đứng yên.
func clear_scripted_move() -> void:
	_scripted_move_input = Vector2.ZERO
	velocity.x = 0.0
	velocity.z = 0.0
	if fsm != null and fsm.states.has("idle") and fsm.current_state != fsm.states.dead:
		fsm.change_state(fsm.states.idle)

## Cho nhân vật tự bước mượt tới target_world_pos (dùng trong cutscene vào/ra cửa hang).
## Dùng chung FSM walk + hướng 8 chiều + trọng lực thật, vẫn khóa bàn phím người chơi.
func walk_to_point(
	target_world_pos: Vector3,
	speed_scale: float = 0.68,
	max_duration: float = 1.4,
	stop_dist: float = 0.35
) -> void:
	_scripted_move_speed_scale = clampf(speed_scale, 0.15, 1.5)
	var elapsed: float = 0.0
	while elapsed < max_duration:
		if not is_instance_valid(self) or not is_inside_tree():
			return
		var delta_xz := Vector2(
			target_world_pos.x - global_position.x,
			target_world_pos.z - global_position.z
		)
		if delta_xz.length() <= stop_dist:
			break
		_scripted_move_input = delta_xz.normalized()
		await get_tree().physics_frame
		if not is_instance_valid(self) or not is_inside_tree():
			return
		elapsed += get_physics_process_delta_time()
	if is_instance_valid(self):
		clear_scripted_move()
		
## Quay mặt theo input, có xử lý thả phím chéo.
func face_input(input: Vector2) -> void:
	if is_overlay_active() or facing_locked:
		return 
	var dir := BaseCharacter.direction_from_input(input, use_8_directions)
	if DIAGONAL_FALLBACK.has(direction) and not DIAGONAL_FALLBACK.has(dir):
		if _diag_left_at < 0.0:
			_diag_left_at = _now()
		if _now() - _diag_left_at < diagonal_release_grace:
			return
	_diag_left_at = -1.0
	change_direction(dir)
