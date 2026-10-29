# res://enemies/enemy_character.gd
class_name EnemyCharacter
extends BaseCharacter

## Khung chung cho mọi quái. Mọi node con đều TÙY CHỌN, gắn cái nào cần:
##
##   <Enemy> (EnemyCharacter)
##   ├── Direction (Node3D)
##   │   ├── FrontRayCast3D      đụng tường chưa?
##   │   ├── DownRayCast3D       phía trước còn đất không?
##   │   ├── DetectPlayerArea3D  người chơi vào tầm chưa?
##   │   └── HurtArea3D          vùng nhận đòn
##   ├── StatsComponent, HealthComponent, StatusComponent
##   ├── SkillCaster            đòn đánh của quái
##   ├── HitFlash               chớp trắng khi trúng đòn
##   └── States                 Idle, Patrol, Chase, Attack, Hurt, ReturnHome, Dead

signal phase_changed(phase: int)

@export_group("Thông tin quái")
@export var data: EnemyData
## Đặt khi thả quái vào map: kéo các Marker3D của khu vực vào. Trống thì đứng yên.
@export var patrol_points: Array[Node3D] = []

@export_group("Tên animation")
## Mặc định theo Constants.Anim. Chỉ đổi khi loài này đặt tên khác.
## Để trống nếu loài này không có: quái giữ nguyên animation đang chạy.
@export var anim_idle: String = Constants.Anim.IDLE
@export var anim_run: String = Constants.Anim.RUN
@export var anim_attack: String = Constants.Anim.ATTACK
@export var anim_hurt: String = Constants.Anim.HURT
@export var anim_die: String = Constants.Anim.DEAD

@onready var skill_caster: SkillCaster = get_node_or_null("SkillCaster")
@onready var hit_flash: HitFlash = get_node_or_null("HitFlash")

var target: Node3D
var home_position: Vector3
var is_hostile := true
var phase := 0
var patrol_index := 0

var front_ray_cast: RayCast3D
var down_ray_cast: RayCast3D
var detect_player_area: Area3D
var hurt_area: HurtArea3D
var found_player: Node3D = null

func _ready() -> void:
	add_to_group(Constants.Groups.ENEMY)
	home_position = global_position
	_init_ray_cast()
	_init_detect_player_area()
	_init_hurt_area()
	_apply_data()
	if fsm == null and has_node("States/Patrol"):
		fsm = FSM.new(self, $States, $States/Patrol, true)
	super._ready()
	if health:
		health.health_changed.connect(_check_phase)
	if stats:
		stats.stat_changed.connect(func(stat, value):
			if stat == Constants.Stat.MOVE_SPEED:
				print("%s tốc độ: %.2f" % [name, value]))
# ---------- Khởi tạo ----------

func _init_ray_cast() -> void:
	front_ray_cast = get_node_or_null("Direction/FrontRayCast3D")
	down_ray_cast = get_node_or_null("Direction/DownRayCast3D")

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
	if skill_caster:
		skill_caster.input_enabled = false

# ---------- Cảm biến ----------

func is_touch_wall() -> bool:
	return front_ray_cast != null and front_ray_cast.is_colliding()

func is_can_fall() -> bool:
	return down_ray_cast != null and not down_ray_cast.is_colliding()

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

# ---------- Nhận đòn ----------

func _on_hit_received(result: DamageResult, _dealt: float) -> void:
	if health and health.is_dead:
		return
	if hit_flash:
		hit_flash.flash()
	var attacker := result.packet.source as Node3D
	if attacker and attacker.is_in_group(Constants.Groups.PLAYER):
		target = attacker
		is_hostile = true                       # quái trung lập nổi giận
	if fsm and fsm.current_state:
		fsm.current_state.take_hit(result)      # state quyết định có bị đẩy lùi không

func is_stagger_immune() -> bool:
	return data != null and (data.stagger_immune or data.is_boss)

# ---------- Mục tiêu và vị trí ----------

func has_valid_target() -> bool:
	return target != null and is_instance_valid(target)

func flat_distance(to: Vector3) -> float:
	var d := to - global_position
	d.y = 0.0
	return d.length()

func distance_to_target() -> float:
	return flat_distance(target.global_position) if has_valid_target() else INF

func is_too_far_from_home() -> bool:
	return data != null and flat_distance(home_position) > data.leash_range

func is_rooted() -> bool:
	return status != null and status.is_rooted()

## Về tới nhà: quái trung lập bình tĩnh lại, quái thường hồi đầy máu.
func reset_at_home() -> void:
	target = null
	is_hostile = data.aggression == EnemyData.Aggression.AGGRESSIVE
	if not data.is_boss:
		health.reset()

# ---------- Phase ----------

func _check_phase(current: float, max_value: float) -> void:
	if data == null or data.phases.is_empty():
		return
	var ratio := current / max_value if max_value > 0.0 else 0.0
	var new_phase := 0
	for i in data.phases.size():
		if ratio <= data.phases[i].below_health_ratio:
			new_phase = i + 1
	if new_phase > phase:
		phase = new_phase
		stats.add_modifier(Constants.Stat.MOVE_SPEED, Constants.ModifierOp.MULTIPLY,
			data.phases[phase - 1].move_speed_multiplier, &"enemy:phase")
		phase_changed.emit(phase)

# ---------- Chọn đòn ----------

## Chọn ngẫu nhiên theo trọng số trong các đòn: hết hồi chiêu, đúng tầm, đủ phase.
func pick_attack() -> EnemyAttack:
	if skill_caster == null or data == null or not has_valid_target():
		return null
	var dist := distance_to_target()
	var pool: Array[EnemyAttack] = []
	var total := 0.0
	for a in data.attacks:
		if a == null or a.skill == null:
			continue
		if a.min_phase > phase or dist < a.min_range or dist > a.max_range:
			continue
		if skill_caster.get_cooldown_left(a.skill) > 0.0:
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
