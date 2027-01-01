extends BaseCharacter
class_name PlayerCharacter

const LEVEL_UP_VFX := preload("res://scenes/effects/level_up_vfx.tscn")

## Thời gian bất tử sau khi trúng đòn (giây). Dài hơn state Hurt để quái áp sát không đánh liên tục.
@export var hurt_invulnerable_time := 0.8
## Nhịp nhấp nháy khi bất tử (giây).
@export var blink_interval := 0.08
@export var diagonal_release_grace := 0.08

@export_group("Ledge Guard")
## Chặn đi xuống NƯỚC / VỰC KHÔNG ĐÁY. Mép đồi cao vẫn rơi xuống tự do.
@export var ledge_guard_enabled := true
## Khoảng cách dò phía trước mũi chân (m). Nhỏ hơn -> đi sát mép bờ hơn.
@export var ledge_probe_distance := 0.30
## Độ cao bắt đầu tia raycast phía trên chân.
@export var ledge_probe_up := 0.85
## Độ sâu tia dò (m) — đủ chạm sàn dưới chân vách cao nhất trong map.
@export var ledge_probe_depth := 40.0
## Chặn nếu cú rơi sâu hơn giá trị này (m). -1 = cho rơi mọi độ cao (chỉ chặn nước / vực).
@export var ledge_block_drop := -1.0
## Cao độ tối thiểu an toàn (trên mực nước SeaWater y ≈ -0.12).
@export var ledge_min_safe_y := 0.35
## Ngưỡng Y nếu rơi xuống nước (do knockback) sẽ tự đưa lại mép bờ an toàn gần nhất.
@export var water_respawn_y := -0.35
## Tên node mặt biển của map: chỉ áp dụng ngưỡng ledge_min_safe_y / water_respawn_y khi map có node này.
## Để trống để luôn áp dụng ngưỡng Y trên mọi map.
@export var sea_water_node_name: StringName = &"SeaWater"
## Layer va chạm mặt đất / cầu tĩnh.
@export_flags_3d_physics var ledge_ground_mask := 1
## Layer của Area3D mặt nước (hồ / suối trên cao). 0 = chỉ dùng ngưỡng ledge_min_safe_y.
@export_flags_3d_physics var ledge_water_mask := 0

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
## Ai đang chặn đi bộ / chạy (nguồn → true). Vẫn cho xoay hướng, bắn skill và mở vòng chọn hệ.
var _move_blocks: Dictionary = {}
var _last_safe_pos := Vector3.ZERO
var _has_safe_pos := false
var _use_water_y_guard := true
## Vững (đứng trong Bãi Gai…): tụ lực tối thượng không bị ngắt khi trúng đòn. Nguồn → true.
var _steady_sources: Dictionary = {}

func _ready() -> void:
	fsm = FSM.new(self, $States, $States/Idle, false)
	super._ready()
	_use_water_y_guard = _has_sea_water_in_scene()
	_last_safe_pos = global_position
	_has_safe_pos = true
	hurt_area.hit_received.connect(_on_hit_received)
	health.died.connect(_on_died)
	CutsceneDirector.player_protection_changed.connect(_on_protection_changed)
	if skill_caster:
		skill_caster.skill_cast.connect(_on_skill_cast)
	if experience:
		experience.leveled_up.connect(_on_leveled_up)
	dash.dash_finished.connect(func(): _last_dash_end = _now())

func _on_leveled_up(_level: int, _points: int) -> void:
	var vfx := LEVEL_UP_VFX.instantiate() as Node3D
	add_child(vfx)
	AudioManager.play_ui(&"player_level_up")   # tiếng lên cấp (không vị trí, luôn nghe rõ)
		
func _on_skill_cast(data: SkillData, _level: int) -> void:
	if health and health.is_dead:
		return
	var inst := skill_caster.get_instance(data.id) if skill_caster else null
	var anim: StringName = inst.get_cast_anim() if inst else data.cast_anim
	if anim == &"":
		return
	var speed := inst.attack_speed() if inst else 1.0
	anim_player.speed_scale = speed              # _update_movement() trả về 1 khi đòn xong
	if inst and not inst.roots_caster():
		# Đòn trước là đòn đứng im (Cast đang chờ 2 frame mới về Idle): thoát Cast ngay,
		# nếu không _can_show_overlay() = false sẽ xóa mất animation phủ.
		_leave_cast_state()
		# Vừa đi vừa đánh: không vào Cast, mặt giữ theo hướng bắn trong lúc animation chạy.
		play_overlay_animation(String(anim), get_animation_length(String(anim)) / speed)
		return
	var cast: FSMState = fsm.states.get("cast")
	if cast:
		cast.begin_anim(anim, inst.get_dash_cancel_delay() if inst else -1.0)

## Đang ở Cast thì rời sang Idle / Fall ngay (đòn nối tiếp là đòn vừa đi vừa đánh).
func _leave_cast_state() -> void:
	var cast: FSMState = fsm.states.get("cast")
	if cast == null or fsm.current_state != cast:
		return
	var next: FSMState = fsm.states.idle if is_on_floor() else fsm.states.get("fall", fsm.states.idle)
	fsm.change_state(next)

func can_use_skills() -> bool:
	return super.can_use_skills() and controls_enabled and not DialogManager.is_running() and not _is_dashing() and not is_skill_blocked()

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
	return not _dash_blocks.is_empty() or (status != null and status.is_rooted())

## Chặn / mở đi bộ và chạy theo nguồn (không khóa skill hay vòng chọn hệ).
func block_movement(source: StringName, on: bool) -> void:
	if on:
		_move_blocks[source] = true
		stop_horizontal()
	else:
		_move_blocks.erase(source)

func is_movement_blocked() -> bool:
	return not _move_blocks.is_empty() or (status != null and status.is_rooted())

## Choáng / Ngủ: khóa cả đi lẫn skill. Trói chỉ khóa đi và lướt (hai hàm trên), vẫn đánh tại chỗ được.
func is_movement_locked() -> bool:
	return super.is_movement_locked() or (status != null and status.is_stunned())
	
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
## Xét state SẮP chạy (change_state() chỉ đổi ở fsm._update(), mà _check_changed_animation()
## chạy trước đó): vừa rời Cast sang Idle trong frame này thì vẫn cho hiện đòn phủ.
func _can_show_overlay() -> bool:
	if fsm == null:
		return false
	var s := fsm.get_pending_state()
	if s == null:
		return false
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

## Cutscene / hội thoại bảo vệ người chơi: gỡ hiệu ứng để độc không giết giữa chừng.
func _on_protection_changed(on: bool) -> void:
	if on and status:
		status.clear()

func _on_died() -> void:
	if status:
		status.clear()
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
	if kb.length() > 0.01 and not is_steady() and fsm.states.has("hurt"):   # Vững: mất máu nhưng không khựng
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
	stop_dist: float = 0.35,
	stop_at_end: bool = true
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
	if stop_at_end and is_instance_valid(self):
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


func _update_movement(delta: float) -> void:
	if anim_player.speed_scale != 1.0 and not is_overlay_active() and fsm.get_pending_state() != fsm.states.get("cast"):
		anim_player.speed_scale = 1.0
	if ledge_guard_enabled and not is_movement_locked() and not has_scripted_move():
		_apply_ledge_guard(delta)
	super._update_movement(delta)
	if not ledge_guard_enabled:
		return
	if is_on_floor() and (not _use_water_y_guard or global_position.y >= ledge_min_safe_y):
		_last_safe_pos = global_position
		_has_safe_pos = true
	elif _has_safe_pos and (
		(_use_water_y_guard and global_position.y < water_respawn_y)
		or (not _use_water_y_guard and global_position.y < _last_safe_pos.y - ledge_probe_depth)
	):
		global_position = _last_safe_pos + Vector3(0.0, 0.25, 0.0)
		velocity = Vector3.ZERO


func _has_sea_water_in_scene() -> bool:
	if sea_water_node_name == &"":
		return true
	var root: Node = owner
	if root == null and get_tree() != null:
		root = get_tree().current_scene
	if root == null:
		return false
	return root.find_child(String(sea_water_node_name), true, false) != null


func _apply_ledge_guard(delta: float) -> void:
	if velocity.x * velocity.x + velocity.z * velocity.z < 0.0001:
		return
	var pos := global_position
	if absf(velocity.x) > 0.001:
		var probe_x := pos + Vector3(velocity.x * delta + signf(velocity.x) * ledge_probe_distance, 0.0, 0.0)
		if not _has_safe_ground_at(probe_x):
			velocity.x = 0.0
	if absf(velocity.z) > 0.001:
		var probe_z := pos + Vector3(0.0, 0.0, velocity.z * delta + signf(velocity.z) * ledge_probe_distance)
		if not _has_safe_ground_at(probe_z):
			velocity.z = 0.0
	# Kiểm tra thêm hướng chéo khi cả X và Z đều còn vận tốc để không trượt lọt góc nhọn 90°
	if absf(velocity.x) > 0.001 and absf(velocity.z) > 0.001:
		var probe_xz := pos + Vector3(
			velocity.x * delta + signf(velocity.x) * ledge_probe_distance,
			0.0,
			velocity.z * delta + signf(velocity.z) * ledge_probe_distance
		)
		if not _has_safe_ground_at(probe_xz):
			if absf(velocity.x) < absf(velocity.z):
				velocity.x = 0.0
			else:
				velocity.z = 0.0


func _has_safe_ground_at(world_pos: Vector3) -> bool:
	var space := get_world_3d().direct_space_state
	if space == null:
		return true
	var from := world_pos + Vector3(0.0, ledge_probe_up, 0.0)
	var to := world_pos - Vector3(0.0, ledge_probe_depth, 0.0)
	var query := PhysicsRayQueryParameters3D.create(from, to, ledge_ground_mask, [get_rid()])
	query.collide_with_areas = false
	var hit := space.intersect_ray(query)
	if hit.is_empty():
		return false # vực không đáy / biển không có đáy
	var ground_y: float = (hit["position"] as Vector3).y
	if _use_water_y_guard and ground_y < ledge_min_safe_y:
		return false # đáy nằm dưới mực nước biển
	if ledge_block_drop >= 0.0 and global_position.y - ground_y > ledge_block_drop:
		return false # tùy chọn: giới hạn độ cao được nhảy xuống
	if ledge_water_mask != 0:
		# Có mặt nước (Area3D) phủ trên sàn → coi là nước, chặn
		var wq := PhysicsRayQueryParameters3D.create(
			from, Vector3(to.x, ground_y - 0.05, to.z), ledge_water_mask, [get_rid()])
		wq.collide_with_areas = true
		wq.collide_with_bodies = false
		if not space.intersect_ray(wq).is_empty():
			return false
	return true
