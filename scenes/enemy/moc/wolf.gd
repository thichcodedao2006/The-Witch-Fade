class_name Wolf
extends LandEnemy

## Sói rừng (Enemy_Design §3.1): quái HUNG HĂNG, áp sát và truy đuổi, phối hợp theo đàn.
## - Thấy người chơi lần đầu: tru (WolfHowlSkill) → báo động các con sói quanh đó.
## - Đuổi nhanh (anim_chase = run), tung bụi chân (dust_puff, giống Lợn cây) khi chạy.
## - Cắn liên tiếp (WolfBiteSkill) rồi nhảy lùi ra xa; ở tầm trung thì vồ lại (WolfPounceSkill).
## - Đi theo đàn: mỗi con chọn một hướng tiếp cận riêng quanh mục tiêu (vây nhiều phía).
##
## Đầu đàn (is_leader, vd. Sói Rễ Cây tím wolf_alpha.tscn): còn sói thường cùng đuổi thì đứng xa
## (leader_keep_distance), hú liên tục ra lệnh cả bầy lao vào; người chơi tới gần (leader_engage_range)
## hoặc bầy chết hết thì mới tự cắn / vồ.
##
## Đòn lấy từ EnemyData.attacks (resources/enemy/moc/wolf.tres). Đòn tru đặt max_range = 0 để
## pick_attack() gốc không bao giờ chọn ngẫu nhiên; Wolf.pick_attack() tự chọn nó đúng 1 lần mỗi lượt đuổi.

const PACK_GROUP := &"wolf"

@export_group("Vây đàn")
## Khi đuổi cùng đàn: mỗi con nhắm một điểm trên vòng tròn bán kính này quanh mục tiêu.
@export var flank_radius := 2.8
## Tới gần điểm vây chừng này (mét) hoặc đã đủ gần mục tiêu thì lao thẳng vào.
@export var flank_engage := 1.0
## Chỉ vây khi mục tiêu còn xa hơn chừng này (mét); gần hơn thì đi thẳng.
@export var flank_min_distance := 3.2

@export_group("Đầu đàn")
## Con đầu đàn: hú ra lệnh, đứng ngoài khi còn sói thường đi theo.
@export var is_leader := false
## Còn bầy: giữ khoảng cách này với mục tiêu (mét).
@export var leader_keep_distance := 6.5
## Còn bầy: người chơi vào gần hơn chừng này (mét) thì tự cắn.
@export var leader_engage_range := 2.6
## Tìm sói đi theo trong bán kính này (mét).
@export var leader_pack_radius := 25.0

@export_group("Bụi chân")
## Bụi bốc lên sau chân khi chạy nhanh / vồ (GPUParticles3D one-shot, giống bụi của Lợn cây). Trống = tắt.
@export var dust_scene: PackedScene = preload("res://scenes/effects/dust_puff.tscn")
@export var dust_interval := 0.16
@export var dust_size := 1.1
## Chỉ tung bụi khi tốc độ ngang vượt mức này (m/s).
@export var dust_min_speed := 4.0

## Vận tốc ngang do skill điều khiển (cắn tới, nhảy lùi, vồ). Ghi đè mọi lệnh dừng của state.
var _drive_velocity := Vector2.ZERO
## Đã tru trong lượt đuổi này chưa (về nhà / sinh lại thì đặt lại).
var _howled := false
var _dust_left := 0.0

func _ready() -> void:
	add_to_group(PACK_GROUP)
	super._ready()

func _physics_process(delta: float) -> void:
	super._physics_process(delta)
	_update_dust(delta)

# =================== Chọn đòn ===================

## Sói thường: lần đầu có mục tiêu là người chơi thì ưu tiên tru (nếu hết hồi chiêu), còn lại chọn
## như thường. Đầu đàn: tru BẤT CỨ khi nào hết hồi chiêu; còn bầy thì chỉ cắn khi người chơi đã sát.
func pick_attack() -> EnemyAttack:
	if skill_caster == null or data == null or not has_valid_target() or is_stunned():
		return null
	if (is_leader or not _howled) and is_targeting_player():
		var howl := _howl_attack()
		if howl:
			return howl
	if is_leader and has_followers():
		if distance_to_target() > leader_engage_range:
			return null
		return _pick_close_attack()
	return super.pick_attack()

## Đòn tru đã hết hồi chiêu (EnemyAttack có anim "howl"). null: không có / đang hồi.
func _howl_attack() -> EnemyAttack:
	for a in data.attacks:
		if a and a.skill and a.anim == "howl" and skill_caster.get_cooldown_left(a.skill) <= 0.0:
			return a
	return null

## Như pick_attack gốc nhưng chỉ các đòn cận chiến (min_range = 0, không phải tru).
func _pick_close_attack() -> EnemyAttack:
	var dist := distance_to_target()
	var pool: Array[EnemyAttack] = []
	var total := 0.0
	for a in data.attacks:
		if a == null or a.skill == null or a.anim == "howl" or a.min_range > 0.0:
			continue
		if not a.allowed_in_phase(phase) or dist > a.max_range:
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

## Đầu đàn: còn sói thường (không phải đầu đàn) sống, đang nhắm cùng mục tiêu, ở gần không.
func has_followers() -> bool:
	if not has_valid_target():
		return false
	for w in pack_hunting(target):
		if (w as Wolf).flat_distance(global_position) <= leader_pack_radius:
			return true
	return false

## WolfHowlSkill gọi khi tru xong.
func mark_howled() -> void:
	_howled = true

func reset_at_home() -> void:
	super.reset_at_home()
	_howled = false

# =================== Vây theo đàn ===================

## Đang đuổi mục tiêu (point = vị trí mục tiêu) cùng các con sói khác: đi tới điểm vây riêng trước.
func move_to_point(point: Vector3, arrive_distance := 0.3) -> bool:
	if is_leader and has_valid_target() and point.is_equal_approx(target.global_position) \
			and has_followers() and distance_to_target() > leader_engage_range:
		return _hold_back()
	if has_valid_target() and point.is_equal_approx(target.global_position):
		var flank := _flank_point()
		if flank != Vector3.INF:
			super.move_to_point(flank, 0.1)
			return false                       # chưa tới mục tiêu thật
	return super.move_to_point(point, arrive_distance)

## Đầu đàn đứng ngoài: giữ khoảng leader_keep_distance với mục tiêu, luôn nhìn về phía nó.
func _hold_back() -> bool:
	var from_target := global_position - target.global_position
	from_target.y = 0.0
	var dist := from_target.length()
	var dir := from_target / dist if dist > 0.01 else -forward()
	if absf(dist - leader_keep_distance) <= 1.0:
		stop_moving()
		face_direction(-dir)
		return false
	super.move_to_point(target.global_position + dir * leader_keep_distance, 0.5)
	if dist < leader_keep_distance:
		face_direction(-dir)               # lùi lại nhưng vẫn nhìn mục tiêu
	return false

## Điểm vây của con này. INF: không cần vây (đi một mình, đã gần, hoặc tới điểm vây rồi).
func _flank_point() -> Vector3:
	var to_target := target.global_position - global_position
	to_target.y = 0.0
	if to_target.length() < flank_min_distance:
		return Vector3.INF
	var pack := pack_hunting(target)
	if pack.size() < 2:
		return Vector3.INF
	var index := pack.find(self)
	# Con đầu đàn (index 0) lao thẳng; các con sau chia đều vòng tròn tính từ hướng con đầu tới.
	if index <= 0:
		return Vector3.INF
	var lead := pack[0] as Node3D
	var base := lead.global_position - target.global_position
	base.y = 0.0
	if base.length() < 0.01:
		base = Vector3.BACK
	var angle := TAU * float(index) / float(pack.size())
	var p := target.global_position + base.normalized().rotated(Vector3.UP, angle) * flank_radius
	var d := p - global_position
	d.y = 0.0
	if d.length() <= flank_engage:
		return Vector3.INF
	return p

## Các con sói THƯỜNG (không tính đầu đàn) còn sống đang nhắm cùng mục tiêu, xếp theo instance id.
func pack_hunting(t: Node3D) -> Array:
	var out: Array = []
	for n in get_tree().get_nodes_in_group(PACK_GROUP):
		var w := n as Wolf
		if w == null or w.is_leader or not w.is_inside_tree() or (w.health and w.health.is_dead):
			continue
		if w.target == t:
			out.append(w)
	out.sort_custom(func(a, b): return a.get_instance_id() < b.get_instance_id())
	return out

# =================== Điều khiển bởi skill ===================

## face = true: quay mặt theo hướng chạy (cắn tới, vồ). false: giữ hướng mặt (nhảy lùi).
func begin_drive(vel: Vector3, face := true) -> void:
	_drive_velocity = Vector2(vel.x, vel.z)
	if face:
		face_direction(vel)

func end_drive() -> void:
	_drive_velocity = Vector2.ZERO
	stop_horizontal()

func is_driving() -> bool:
	return _drive_velocity != Vector2.ZERO

## Đang ở state Attack (bị đánh khựng / choáng / chết thì đòn phải dừng).
func is_attacking() -> bool:
	return fsm != null and fsm.current_state == fsm.states.get("attack") \
		and not (health and health.is_dead)

func _update_movement(delta: float) -> void:
	if is_driving():
		velocity.x = _drive_velocity.x     # chạy sau fsm._update: State Attack có stop_horizontal()
		velocity.z = _drive_velocity.y
	super._update_movement(delta)

# =================== Bụi chân ===================

func _update_dust(delta: float) -> void:
	if dust_scene == null or not is_on_floor():
		return
	var h := Vector3(velocity.x, 0.0, velocity.z)
	if h.length() < dust_min_speed:
		_dust_left = 0.0
		return
	_dust_left -= delta
	if _dust_left > 0.0:
		return
	_dust_left = dust_interval
	spawn_dust(h.normalized())

## Một đám bụi bốc lên sau chân (lấy từ PoolManager, tự trả khi xong).
func spawn_dust(dir: Vector3, scale_mult := 1.0) -> void:
	if dust_scene == null or not is_inside_tree():
		return
	var pos := global_position - dir * 0.6 + Vector3.UP * 0.05
	var puff := PoolManager.acquire(dust_scene, get_tree().current_scene, pos) as GPUParticles3D
	if puff == null:
		return
	puff.scale = Vector3.ONE * dust_size * scale_mult
	puff.amount_ratio = 0.7
	puff.speed_scale = 1.0
	puff.one_shot = true
	PoolManager.release_on(puff, &"finished")
	puff.restart()

## Điểm miệng / đỉnh đầu hiện trên màn hình (sprite sói: đầu cao ~2,1 m, lệch về phía trước ~0,5 m).
func head_top_position() -> Vector3:
	var head := get_node_or_null("HeadPoint") as Node3D
	var y := head.position.y if head else 2.0
	return global_position + Vector3.UP * y + forward() * 0.5

# =================== Sinh lại ===================

func reset_for_spawn() -> void:
	end_drive()
	_howled = false
	super.reset_for_spawn()
