# res://enemies/core/enemy_character.gd
class_name EnemyCharacter
extends BaseCharacter

## Phần chung của mọi quái: dữ liệu, phát hiện người chơi, nhận đòn, hung hăng / trung tính,
## về nhà, phase, chọn đòn.
## KIỂU DI CHUYỂN do lớp con quyết định (LandEnemy đi đất, FlyingEnemy bay) bằng cách ghi đè
## move_to_point() và is_path_blocked(). State chỉ quyết định KHI NÀO làm gì.
##
##   <Enemy>
##   ├── Direction (Node3D)
##   │   ├── DetectPlayerArea3D  người chơi vào tầm chưa?
##   │   └── HurtArea3D          vùng nhận đòn
##   ├── StatsComponent, HealthComponent, StatusComponent
##   ├── SkillCaster            đòn đánh của quái
##   ├── HitFlash               chớp trắng khi trúng đòn
##   └── States                 Idle, Patrol, Chase, Attack, Hurt, Return_Home, Dead

## Bị báo động / bị bắn từ xa: bỏ qua lose_range cho tới khi vào tầm hoặc hết giờ.
const PURSUE_GRACE := 6.0
var _pursue_until := 0.0
var _leash_bonus := 0.0

signal phase_changed(phase: int)
## Vừa có mục tiêu do TỰ phát hiện hoặc bị đánh. EnemyGroup nghe để báo động cả đàn.
signal alerted(new_target: Node3D)

@export_group("Thông tin quái")
@export var data: EnemyData
## Đặt khi thả quái vào map: kéo các Marker3D của khu vực vào.
## Trống: đi lòng vòng quanh nhà nếu data.wander_radius > 0, không thì đứng yên.
@export var patrol_points: Array[Node3D] = []

@export_group("Tên animation")
## Mặc định theo Constants.Anim. Chỉ đổi khi loài này đặt tên khác.
## Để trống nếu loài này không có: quái giữ nguyên animation đang chạy.
@export var anim_idle: String = Constants.Anim.IDLE
## Di chuyển thường: đi tuần (Patrol), về nhà (ReturnHome).
@export var anim_run: String = Constants.Anim.RUN
## Di chuyển khi đuổi theo mục tiêu (Chase).
@export var anim_chase: String = Constants.Anim.RUN
## Đang đuổi nhưng đã đứng sát mục tiêu. Quái bay vờn quanh thì đặt giống anim_chase.
@export var anim_chase_still: String = Constants.Anim.IDLE
## Dùng khi EnemyAttack không ghi animation riêng.
@export var anim_attack: String = Constants.Anim.ATTACK
@export var anim_hurt: String = Constants.Anim.HURT
@export var anim_die: String = Constants.Anim.DEAD
## Bị Choáng / Ngủ (state Disabled). Trống: dùng anim_idle (chưa có anim riêng).
@export var anim_disabled: String = ""
## Lúc cutscene giữ thế giới: vẫn chạy animation đứng yên (Ong vỗ cánh), AI thì dừng.
@export var animate_when_held := true

@export_group("Khi chết")
## true: chạy hết anim chết, giữ khung cuối, nhấp nháy rồi biến mất (không chìm xuống đất).
@export var death_blink := false
## Thời gian nhấp nháy (giây), nháy nhanh dần.
@export var death_blink_time := 0.9

@onready var skill_caster: SkillCaster = get_node_or_null("SkillCaster")
@onready var hit_flash: HitFlash = get_node_or_null("HitFlash")

var target: Node3D
var home_position: Vector3
var is_hostile := true
var phase := 0
var patrol_index := 0
## Đi tuần vừa bị chặn (LandEnemy): Idle kế tiếp chỉ đứng chờ ngắn rồi quay đầu đi tiếp.
var quick_turn := false

var detect_player_area: Area3D
var hurt_area: HurtArea3D
var found_player: Node3D = null
var _freeze_until := 0.0
var _held := false
# Animation lúc bị giữ: tên + vị trí lúc bắt đầu giữ, để nhả ra thì khớp lại với logic
var _held_anim := ""
var _held_anim_pos := 0.0
var _held_anim_loops := true
var _launching := false
var _spawn_sprite_pos := Vector3.ZERO
var _spawn_gravity := true
## Tween chìm xác của state Dead. Reset thì phải dừng.
var death_tween: Tween

func _ready() -> void:
	_spawn_sprite_pos = sprite.position if sprite else Vector3.ZERO
	_spawn_gravity = gravity_enabled
	add_to_group(Constants.Groups.ENEMY)
	add_to_group(DistanceSleep.GROUP)
	can_rest = true
	home_position = global_position
	_init_detect_player_area()
	_init_hurt_area()
	_apply_data()
	if status:
		status.status_applied.connect(_on_status_applied)
	if fsm == null and has_node("States/Idle"):
		fsm = FSM.new(self, $States, $States/Idle, false)
	super._ready()
	if health:
		health.health_changed.connect(_check_phase)
	CutsceneDirector.join_world_hold(self)
	CutsceneDirector.player_protection_changed.connect(_on_player_protection_changed)

# =================== Khởi tạo ===================

func _init_detect_player_area() -> void:
	detect_player_area = get_node_or_null("Direction/DetectPlayerArea3D")
	if detect_player_area:
		detect_player_area.body_entered.connect(_on_body_entered)
		detect_player_area.body_exited.connect(_on_body_exited)

func _init_hurt_area() -> void:
	hurt_area = get_node_or_null("Direction/HurtArea3D") as HurtArea3D
	if hurt_area:
		hurt_area.hit_received.connect(_on_hit_received)

## Phân phối số liệu từ EnemyData xuống các component.
func _apply_data() -> void:
	if data == null:
		push_warning("%s: chưa gán EnemyData" % name)
		return
	is_hostile = data.aggression == EnemyData.Aggression.AGGRESSIVE
	if stats:
		stats.set_base(Constants.Stat.MAX_HEALTH, data.max_health)
		stats.set_base(Constants.Stat.DEFENSE, data.defense)
		stats.set_base(Constants.Stat.MOVE_SPEED, data.move_speed)
		stats.set_base(Constants.Stat.SPELL_DAMAGE, data.spell_damage)
	if hurt_area:
		hurt_area.element = data.element
	if status:
		status.resistances = data.status_resistances
		status.is_boss = data.is_boss
		status.is_miniboss = data.is_miniboss
	if skill_caster:
		skill_caster.input_enabled = false

# =================== Di chuyển (lớp con ghi đè) ===================

## Có được phép di chuyển không: không bị Trói, không bị khóa (bị giật, cast skill…).
func can_move() -> bool:
	return not is_rooted() and not is_movement_locked()

## Di chuyển về phía point trên mặt phẳng ngang. Trả về true khi đã tới nơi.
## Bản gốc: đi thẳng, không kiểm tra gì. LandEnemy thêm tránh tường / vực, FlyingEnemy thêm giữ độ cao.
func move_to_point(point: Vector3, arrive_distance := 0.3) -> bool:
	if not can_move():
		stop_moving()
		return false
	var to := point - global_position
	to.y = 0.0
	if to.length() <= arrive_distance:
		stop_moving()
		return true
	var dir := to.normalized()
	var speed := get_move_speed()
	velocity.x = dir.x * speed
	velocity.z = dir.z * speed
	face_direction(dir)
	return false

## Dừng di chuyển ngang.
func stop_moving() -> void:
	velocity.x = 0.0
	velocity.z = 0.0

## Đường phía trước có bị chặn không (tường, vực…). Lớp con ghi đè; bản gốc: không bao giờ.
func is_path_blocked() -> bool:
	return false

## Quay mặt theo hướng trên mặt phẳng ngang.
func face_direction(dir: Vector3) -> void:
	if dir.length() > 0.01:
		change_direction(BaseCharacter.direction_to(global_position, global_position + dir))

## Điểm ngẫu nhiên quanh nhà để đi lòng vòng (khi không có patrol_points).
func random_wander_point() -> Vector3:
	var r: float = data.wander_radius if data else 0.0
	if r <= 0.0:
		return home_position
	var angle := randf() * TAU
	var dist := sqrt(randf()) * r                 # rải đều trong hình tròn
	return home_position + Vector3(cos(angle), 0.0, sin(angle)) * dist

## Có cách nào đi tuần không: có điểm tuần, hoặc có bán kính đi lòng vòng.
func can_wander() -> bool:
	return not patrol_points.is_empty() or (data != null and data.wander_radius > 0.0)

# =================== Phát hiện người chơi ===================

func enable_check_player_in_sight() -> void:
	if detect_player_area:
		detect_player_area.get_node("CollisionShape3D").set_deferred("disabled", false)

func disable_check_player_in_sight() -> void:
	if detect_player_area:
		detect_player_area.get_node("CollisionShape3D").set_deferred("disabled", true)

func _on_body_entered(body: Node3D) -> void:
	if not body.is_in_group(Constants.Groups.PLAYER):
		return
	found_player = body
	if is_hostile and can_target_player() and not is_targeting_player():
		target = body                       # bỏ dân làng, quay sang người chơi
		alerted.emit(body)
	_on_player_in_sight(body.global_position)

func _on_body_exited(body: Node3D) -> void:
	if body != found_player:
		return
	found_player = null
	_on_player_not_in_sight()

## Lớp con ghi đè nếu cần.
func _on_player_in_sight(_player_pos: Vector3) -> void:
	pass

func _on_player_not_in_sight() -> void:
	pass

# =================== Nhận đòn ===================

func _on_hit_received(result: DamageResult, _dealt: float) -> void:
	if health and health.is_dead:
		return
	if hit_flash:
		hit_flash.flash()
	var attacker := result.packet.source as Node3D
	if attacker and attacker.is_in_group(Constants.Groups.PLAYER):
		var is_new := not is_targeting_player()
		target = attacker
		_begin_pursuit(attacker)
		is_hostile = true                       # quái trung tính nổi giận
		if is_new:
			alerted.emit(attacker)
	if fsm and fsm.current_state:
		fsm.current_state.take_hit(result)      # state quyết định có bị đẩy lùi không

func is_stagger_immune() -> bool:
	return data != null and (data.stagger_immune or data.is_boss)

func is_flying() -> bool:
	return data != null and data.is_flying
	
## Dính hiệu ứng khóa hành động (Choáng, Ngủ): vào state Disabled, đứng im tới khi hết.
func _on_status_applied(s: StatusData, _stacks: int) -> void:
	if not s.blocks_actions or (health and health.is_dead) or fsm == null:
		return
	if fsm.states.has("disabled") and fsm.current_state != fsm.states.get("dead"):
		fsm.change_state(fsm.states.disabled)

# =================== Mục tiêu và vị trí ===================

## Bắt đầu lao tới mục tiêu ở xa: nới leash đủ để tới được chỗ mục tiêu.
func _begin_pursuit(t: Node3D) -> void:
	_pursue_until = Time.get_ticks_msec() / 1000.0 + PURSUE_GRACE
	if data and data.strict_leash:
		return                                  # giới hạn cứng: không nới leash
	var d := t.global_position - home_position
	d.y = 0.0
	_leash_bonus = maxf(_leash_bonus, d.length())

## Mục tiêu đã chạy khỏi lose_range chưa. Đang lao tới thì chưa tính, vào tầm một lần là hết ân hạn.
func has_lost_target() -> bool:
	if data == null:
		return false
	if distance_to_target() <= data.lose_range:
		_pursue_until = 0.0
		return false
	return Time.get_ticks_msec() / 1000.0 > _pursue_until

## Có được nhắm người chơi không (cutscene đang bảo vệ người chơi thì không).
func can_target_player() -> bool:
	return not CutsceneDirector.is_player_protected()

func _on_player_protection_changed(on: bool) -> void:
	if health and health.is_dead:
		return
	if _held:
		return                                 # thế giới đang dừng: giữ nguyên mục tiêu, nhả ra là chạy tiếp
	if on:
		if is_targeting_player():
			target = null                      # bỏ người chơi; EnemyGroup sẽ cho đi quấy NPC lại
	elif found_player and is_hostile and not is_targeting_player():
		target = found_player                  # hết cutscene mà người chơi đang trong tầm → lao vào ngay
		alerted.emit(found_player)

func has_valid_target() -> bool:
	return target != null and is_instance_valid(target)

func flat_distance(to: Vector3) -> float:
	var d := to - global_position
	d.y = 0.0
	return d.length()

func distance_to_target() -> float:
	return flat_distance(target.global_position) if has_valid_target() else INF

func is_too_far_from_home() -> bool:
	return data != null and flat_distance(home_position) > data.leash_range + _leash_bonus

## Khối dò đường, dùng lại cho mọi lần dò: tạo mới mỗi lần thì đàn heo đuổi người chơi tốn hơn cả phần va chạm.
var _probe: PhysicsShapeQueryParameters3D
static var _probe_balls := {}            # bán kính → khối cầu, mọi con dùng chung

## Quét một khối cầu cỡ thân quái theo đường ngang tới point: có vướng cây / đá / tường không.
## max_length > 0: chỉ quét chừng đó mét đầu.
func has_clear_path_to(point: Vector3, max_length := 0.0, radius := 0.7) -> bool:
	var motion := point - global_position
	motion.y = 0.0
	if max_length > 0.0:
		motion = motion.limit_length(max_length)
	if _probe == null:
		_probe = PhysicsShapeQueryParameters3D.new()
		_probe.collision_mask = (1 << (Constants.Layers.WORLD - 1)) | (1 << (Constants.Layers.SKILL_WALL - 1))
		_probe.exclude = [get_rid()]
	if not _probe_balls.has(radius):
		var ball := SphereShape3D.new()
		ball.radius = radius
		_probe_balls[radius] = ball
	_probe.shape = _probe_balls[radius]
	_probe.transform = Transform3D(Basis.IDENTITY, global_position + Vector3.UP * (radius + 0.3))
	_probe.motion = motion
	return get_world_3d().direct_space_state.cast_motion(_probe)[0] >= 1.0

func is_rooted() -> bool:
	return status != null and status.is_rooted()
	
func is_stunned() -> bool:
	return status != null and status.is_stunned()

## Bị báo động từ bên ngoài (đồng loại trong đàn). KHÔNG phát lại alerted để không lan vòng tròn.
## Đang về nhà (ReturnHome) thì không nghe: tránh bị kéo qua lại ở mép leash.
func alert(new_target: Node3D) -> void:
	if not can_target_player() and new_target and new_target.is_in_group(Constants.Groups.PLAYER):
		return
	if (health and health.is_dead) or is_targeting_player():   
		return
	if fsm and fsm.current_state == fsm.states.get("returnhome"):
		return
	target = new_target
	is_hostile = true
	_begin_pursuit(new_target)

## Đang lơ lửng vì bị hất lên (state Hurt chờ chạm đất mới thoát). Quái bay ghi đè trả false.
func is_airborne() -> bool:
	return not is_on_floor() or velocity.y > 0.0

## Về tới nhà: bỏ mục tiêu, quái trung tính bình tĩnh lại. Không hồi máu.
func reset_at_home() -> void:
	target = null
	is_hostile = data.aggression == EnemyData.Aggression.AGGRESSIVE
	_pursue_until = 0.0
	_leash_bonus = 0.0

func is_targeting_player() -> bool:
	return has_valid_target() and target.is_in_group(Constants.Groups.PLAYER)

## Đuổi một NPC cho có (EnemyGroup gọi). Không phát alerted: đuổi dân không báo động cả đàn.
## Đã có mục tiêu, đang về nhà, hoặc NPC ở quá xa thì bỏ qua.
func harass(npc: Node3D) -> void:
	if (health and health.is_dead) or has_valid_target() or not is_instance_valid(npc):
		return
	if fsm and fsm.current_state == fsm.states.get("returnhome"):
		return
	if data and flat_distance(npc.global_position) > data.lose_range:
		return
	target = npc
# =================== Phase ===================

func _check_phase(current: float, max_value: float) -> void:
	if data == null or data.phases.is_empty() or stats == null:
		return
	var ratio := current / max_value if max_value > 0.0 else 0.0
	var new_phase := 0
	for i in data.phases.size():
		if ratio <= data.phases[i].below_health_ratio:
			new_phase = i + 1
	enter_phase(new_phase)

## Sang phase mới. Không lùi về phase thấp hơn.
func enter_phase(new_phase: int) -> void:
	if new_phase <= phase or data == null or new_phase > data.phases.size() or stats == null:
		return
	phase = new_phase
	var p := data.phases[phase - 1]
	stats.add_modifier(Constants.Stat.MOVE_SPEED, Constants.ModifierOp.MULTIPLY,
		p.move_speed_multiplier, &"enemy:phase")
	stats.add_modifier(Constants.Stat.DAMAGE_DEALT, Constants.ModifierOp.MULTIPLY,
		p.damage_multiplier, &"enemy:phase")
	phase_changed.emit(phase)

# =================== Chọn đòn ===================

## Chọn ngẫu nhiên theo trọng số trong các đòn: hết hồi chiêu, đúng tầm, đủ phase.
func pick_attack() -> EnemyAttack:
	if skill_caster == null or data == null or not has_valid_target() or is_stunned():
		return null
	var dist := distance_to_target()
	var pool: Array[EnemyAttack] = []
	var total := 0.0
	for a in data.attacks:
		if a == null or a.skill == null:
			continue
		if not a.allowed_in_phase(phase) or dist < a.min_range or dist > a.max_range:
			continue
		if skill_caster.get_cooldown_left(a.skill) > 0.0:
			continue
		if a.needs_clear_path and not has_clear_path_to(target.global_position):
			continue
		pool.append(a)
		total += a.weight
	if pool.is_empty():
		return null
	var roll := randf() * total
	for a in pool:
		roll -= a.weight
		if roll <= 0.0:
			return a
	return pool.back()

func _on_died() -> void:
	if fsm and fsm.states.has("dead"):
		fsm.change_state(fsm.states.dead)

# =================== Hiệu ứng ===================

## Cutscene / hội thoại giữ thế giới: dừng AI, di chuyển, hiệu ứng (đứng nguyên trạng thái đang có).
## animate_when_held: animation vẫn chạy; đòn đánh dở (không lặp) chạy hết thì chuyển sang anim_idle.
## Nhả ra: animation quay về đúng chỗ lúc bắt đầu giữ, logic chạy tiếp như chưa có gì xảy ra.
func set_held(on: bool) -> void:
	if on == _held:
		return
	_held = on
	if on:
		velocity = Vector3.ZERO
		_refresh_process_mode()
		if animate_when_held:
			_hold_animation(true)
	else:
		_hold_animation(false)
		_refresh_process_mode()

## Cho AnimationPlayer chạy riêng trong lúc quái bị tắt xử lý.
func _hold_animation(on: bool) -> void:
	if anim_player == null:
		return
	if on:
		_held_anim = anim_player.current_animation
		_held_anim_pos = anim_player.current_animation_position if _held_anim != "" else 0.0
		_held_anim_loops = _held_anim == "" \
			or anim_player.get_animation(_held_anim).loop_mode != Animation.LOOP_NONE
		# PAUSABLE: chạy dù cha bị tắt, nhưng vẫn dừng khi cả game tạm dừng (menu)
		anim_player.process_mode = Node.PROCESS_MODE_PAUSABLE
		if not anim_player.animation_finished.is_connected(_on_held_anim_finished):
			anim_player.animation_finished.connect(_on_held_anim_finished)
		if _held_anim == "" or not anim_player.is_playing():
			_on_held_anim_finished(_held_anim)
		return
	if anim_player.animation_finished.is_connected(_on_held_anim_finished):
		anim_player.animation_finished.disconnect(_on_held_anim_finished)
	anim_player.process_mode = Node.PROCESS_MODE_INHERIT
	# Đòn đánh dở: trả animation về đúng khung lúc dừng để khớp với thời gian gồng / ra đòn
	if not _held_anim_loops and _held_anim != "" and anim_player.has_animation(_held_anim):
		anim_player.play(_held_anim)
		anim_player.seek(_held_anim_pos, true)
	_held_anim = ""

## Animation không lặp chạy hết lúc đang bị giữ: chuyển sang đứng yên (Ong vỗ cánh).
func _on_held_anim_finished(_anim_name: StringName) -> void:
	if not _held or (health and health.is_dead):
		return
	var idle := resolve_animation(anim_idle)
	if idle != "" and anim_player.current_animation != idle:
		anim_player.play(idle)

## Bị hất bay theo đường vòng cung tới điểm `to` trong `time` giây (vd. MOC-09 Rừng Gai văng quái
## ra ngoài mép rừng). Trong lúc bay: tắt trọng lực, không nhận vận tốc, state đang có (Disabled…)
## vẫn chạy. Quái bay giữ độ cao của `to`. Gọi bằng await để biết lúc chạm đích.
func launch_to(to: Vector3, time: float, height: float) -> void:
	_launching = true
	var from := global_position
	var had_gravity := gravity_enabled
	gravity_enabled = false
	velocity = Vector3.ZERO
	var t := 0.0
	while t < time:
		await get_tree().physics_frame
		if not is_instance_valid(self) or (health and health.is_dead):
			break
		t += get_physics_process_delta_time()
		var k := minf(t / maxf(time, 0.01), 1.0)
		var p := from.lerp(to, k)
		p.y += sin(k * PI) * height
		global_position = p
		velocity = Vector3.ZERO
	if is_instance_valid(self):
		gravity_enabled = had_gravity
		_launching = false

func is_launching() -> bool:
	return _launching

## Chết ngay (vd. bị văng vào chỗ không có chỗ đứng): trừ hết máu → state Dead như bị giết.
func kill(source: Node = null) -> void:
	if health and not health.is_dead:
		health.take_damage(health.current + 1.0, source)


## Đóng băng quái trong seconds giây thật: dừng mọi xử lý (di chuyển, FSM, animation, hiệu ứng).
## Gọi chồng nhau thì giữ tới mốc muộn nhất.
func freeze(seconds: float) -> void:
	var now := Time.get_ticks_msec() / 1000.0
	var first := _freeze_until <= now
	_freeze_until = maxf(_freeze_until, now + seconds)
	if not first:
		return
	_refresh_process_mode()
	while is_frozen():
		await get_tree().create_timer(0.05, true, false, true).timeout
		if not is_instance_valid(self):
			return
	_refresh_process_mode()                      # vẫn bị cutscene giữ hoặc đang ngủ thì chưa chạy lại

func is_frozen() -> bool:
	return Time.get_ticks_msec() / 1000.0 < _freeze_until

func _refresh_process_mode() -> void:
	process_mode = Node.PROCESS_MODE_DISABLED if _held or _asleep or is_frozen() else Node.PROCESS_MODE_INHERIT

## Đang đánh / đuổi người chơi, đang chết, đang bị giữ hay đóng băng thì không ngủ. Boss và tinh anh không bao giờ
## ngủ. Đàn đang quấy dân làng (EnemyGroup.harass) thì ngủ được: dân hết bị đuổi sẽ về nhà, lại gần thì đuổi tiếp.
func can_sleep() -> bool:
	if _held or _launching or is_frozen() or is_targeting_player() or (health and health.is_dead):
		return false
	return data == null or not (data.is_boss or data.is_miniboss)

# =================== Sinh lại (Pool / EnemyGroup) ===================

func _on_pool_acquire() -> void:
	reset_for_spawn()

func _on_pool_release() -> void:
	target = null
	found_player = null
	velocity = Vector3.ZERO

## Đưa quái về như vừa sinh tại vị trí hiện tại: đầy máu, hết hiệu ứng, không mục tiêu, state Idle.
func reset_for_spawn() -> void:
	if death_tween and death_tween.is_valid():
		death_tween.kill()
	death_tween = null
	home_position = global_position
	velocity = Vector3.ZERO
	target = null
	found_player = null
	is_hostile = data == null or data.aggression == EnemyData.Aggression.AGGRESSIVE
	phase = 0
	patrol_index = 0
	_pursue_until = 0.0
	_leash_bonus = 0.0
	_launching = false
	_freeze_until = 0.0
	_asleep = false                      # lấy từ kho ra: có thể đã ngủ lúc về kho
	gravity_enabled = _spawn_gravity
	unlock_movement()
	clear_overlay_animation()
	if status:
		status.clear()
	if stats:
		stats.remove_by_source(&"enemy:phase")
		stats.clear_timed_modifiers()
	if health:
		health.reset()
	if sprite:
		sprite.position = _spawn_sprite_pos
		sprite.visible = true            # kiểu chết nhấp nháy có thể đã ẩn sprite
	if hit_flash:
		hit_flash.reset()
	if hurt_area:
		hurt_area.set_deferred("monitorable", true)
	enable_check_player_in_sight()
	var body_shape := get_node_or_null("CollisionShape3D") as CollisionShape3D
	if body_shape:
		body_shape.set_deferred("disabled", false)
	if fsm:
		fsm.change_state(fsm.default_state)
	var world_held := CutsceneDirector.is_world_held()
	if _held != world_held:
		set_held(world_held)
	else:
		_refresh_process_mode()
