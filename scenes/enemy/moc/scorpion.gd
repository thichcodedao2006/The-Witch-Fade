class_name Scorpion
extends LandEnemy

## Bọ cạp ba nọc (tinh anh). Đi lẻ: kẹp, gắp chích, phóng độc từ đuôi. Từ 2 con trở lên có đòn bầy "Vây nọc":
## 1. Một con phóng độc vào chỗ người chơi đứng (ScorpionVenomSkill). Dính thì bị trói chân.
## 2. Cả bầy áp sát rồi LẦN LƯỢT húc càng (ScorpionChargeSkill), cách nhau charge_gap giây: phải dài hơn
##    thời gian bất tử sau khi trúng đòn của người chơi (0,8 s), nếu không các cú sau vô hại.
## Né được độc thì bầy không húc.
##
## Nổi điên: một con xuống dưới mốc máu của EnemyData.phases thì mọi bọ cạp quanh đó cùng nổi điên
## (hàng 1 của bảng màu, nhanh hơn, đau hơn, húc hai lần). Giữ tới khi chết / sinh lại.

const PACK_GROUP := &"scorpion"
const NO_ORDER := -INF
## Hàng bảng màu lúc bình thường / nổi điên (tools/sprite_palette/add_palette_rows.py).
const ROW_CALM := 0
const ROW_ENRAGED := 1

@export_group("Bầy đàn")
## Bọ cạp cách nhau trong bán kính này (mét) tính là cùng bầy: báo động, đòn bầy, nổi điên.
@export var pack_radius := 16.0
@export var min_pack_size := 2
## Hồi chiêu chung của đòn bầy (giây).
@export var volley_cooldown := 14.0
@export var venom_attack_id: StringName = &"ENM-SCORP-VENOM"

@export_group("Húc càng theo lượt")
## Đòn húc lúc bình thường / nổi điên. Để ngoài EnemyData.attacks: chỉ dùng khi tới lượt.
@export var charge_attack: EnemyAttack
@export var charge_attack_enraged: EnemyAttack
## Từ lúc độc trúng tới lúc con đầu lấy đà.
@export var charge_delay := 0.5
@export var charge_gap := 0.9
## Con đang nổi điên húc hai lần: con sau phải chờ thêm chừng này giây.
@export var charge_gap_second := 0.85
## Lỡ lượt quá chừng này giây (đang khựng, đang đánh dở) thì bỏ lượt.
@export var charge_late_max := 1.0
## Chờ tới lượt thì đứng cách người chơi chừng này mét.
@export var charge_stand_distance := 4.2
## Nhân tốc độ chạy lúc áp sát.
@export var rally_speed_mult := 2.0

@onready var charge_hit_area: HitArea3D = get_node_or_null("Direction/ChargeHitArea3D") as HitArea3D

## Vận tốc ngang do skill húc điều khiển. Ghi đè mọi lệnh dừng của state.
var _drive_velocity := Vector2.ZERO
var _volley_left := 0.0
## Giây còn lại tới lượt húc. NO_ORDER: không có lượt.
var _charge_in := NO_ORDER
var _charge_leads := false
## Phía đứng chờ lượt, tính từ người chơi.
var _charge_side := Vector3.BACK

func _ready() -> void:
	add_to_group(PACK_GROUP)
	phase_changed.connect(_on_phase_changed)
	alerted.connect(_on_alerted)
	super._ready()

func _physics_process(delta: float) -> void:
	_volley_left = maxf(_volley_left - delta, 0.0)
	if has_charge_order():
		_charge_in -= delta
		if _charge_in < -charge_late_max:
			_charge_in = NO_ORDER
	super._physics_process(delta)

# =================== Bầy ===================

## Bọ cạp khác còn sống trong pack_radius.
func pack_nearby() -> Array[Scorpion]:
	var out: Array[Scorpion] = []
	for n in get_tree().get_nodes_in_group(PACK_GROUP):
		var s := n as Scorpion
		if s == null or s == self or (s.health and s.health.is_dead):
			continue
		if s.flat_distance(global_position) <= pack_radius:
			out.append(s)
	return out

## Cả bầy đang nhắm mục tiêu t, con này đứng đầu.
func pack_hunting(t: Node3D) -> Array[Scorpion]:
	var out: Array[Scorpion] = []
	if not (health and health.is_dead):
		out.append(self)
	for s in pack_nearby():
		if s.target == t:
			out.append(s)
	return out

func _on_alerted(new_target: Node3D) -> void:
	for s in pack_nearby():
		s.alert(new_target)

# =================== Chọn đòn ===================

func pick_attack() -> EnemyAttack:
	if skill_caster == null or data == null or not has_valid_target() or is_stunned():
		return null
	if has_charge_order():
		if _charge_in > 0.0:
			return null                        # chờ tới lượt
		return charge_attack_enraged if is_enraged() else charge_attack
	var in_pack := is_targeting_player() and pack_hunting(target).size() >= min_pack_size
	if in_pack and _volley_left <= 0.0:
		var venom := _venom_attack()
		if venom and distance_to_target() <= venom.max_range:
			return venom
	var picked := super.pick_attack()
	if in_pack and picked and picked.skill.id == venom_attack_id:
		return null                            # đi bầy: độc chỉ dùng để mở đòn bầy
	return picked

func _venom_attack() -> EnemyAttack:
	for a in data.attacks:
		if a and a.skill and a.skill.id == venom_attack_id and skill_caster.get_cooldown_left(a.skill) <= 0.0:
			return a
	return null

# =================== Đòn bầy (skill gọi) ===================

## ScorpionVenomSkill gọi lúc dựng đuôi. true: đây là đòn bầy (trúng thì trói và cả bầy húc).
func begin_volley() -> bool:
	if not is_targeting_player():
		return false
	var pack := pack_hunting(target)
	if pack.size() < min_pack_size:
		return false
	for s in pack:
		s._volley_left = volley_cooldown
	return true

## Độc đã trói được t: xếp lượt húc cho cả bầy, con vừa phóng độc húc trước.
## Con thứ 2, 4… húc đón đầu, xen kẽ để người chơi không né mọi cú bằng cùng một cách.
func order_charge(t: Node3D) -> void:
	var delay := charge_delay
	var pack := pack_hunting(t)
	var side := global_position - t.global_position
	side.y = 0.0
	side = side.normalized() if side.length() > 0.01 else Vector3.BACK
	for i in pack.size():
		pack[i]._take_charge_order(delay, i % 2 == 1, side.rotated(Vector3.UP, TAU * i / pack.size()))
		delay += charge_gap + (charge_gap_second if pack[i].is_enraged() else 0.0)

func _take_charge_order(delay: float, leads: bool, side: Vector3) -> void:
	_charge_in = delay
	_charge_leads = leads
	_charge_side = side
	fsm.states.chase.rest(0.0)
	if stats:
		stats.add_modifier(Constants.Stat.MOVE_SPEED, Constants.ModifierOp.MULTIPLY,
			rally_speed_mult, &"scorpion:rally", delay)

func has_charge_order() -> bool:
	return _charge_in != NO_ORDER

## ScorpionChargeSkill gọi khi bắt đầu húc. Trả về: có húc đón đầu không.
func use_charge_order() -> bool:
	_charge_in = NO_ORDER
	return _charge_leads

## Đang chờ lượt húc: tản ra vây quanh, mỗi con một phía cách người chơi charge_stand_distance.
func move_to_point(point: Vector3, arrive_distance := 0.3) -> bool:
	if not has_charge_order() or not has_valid_target() or not point.is_equal_approx(target.global_position):
		return super.move_to_point(point, arrive_distance)
	# Đi men theo vòng tròn quanh người chơi, không cắt ngang qua người
	var now := global_position - point
	now.y = 0.0
	now = now.normalized() if now.length() > 0.01 else _charge_side
	var turn := clampf(now.signed_angle_to(_charge_side, Vector3.UP), -PI / 4.0, PI / 4.0)
	if super.move_to_point(point + now.rotated(Vector3.UP, turn) * charge_stand_distance, 0.5):
		face_direction(point - global_position)
	return false

## Đã tới phiên đòn bầy thì không bỏ về giữa chừng dù người chơi bị đẩy ra xa.
func is_too_far_from_home() -> bool:
	return not has_charge_order() and super.is_too_far_from_home()

func has_lost_target() -> bool:
	return not has_charge_order() and super.has_lost_target()

# =================== Nổi điên ===================

func is_enraged() -> bool:
	return phase > 0

func _on_phase_changed(new_phase: int) -> void:
	_set_palette_row(ROW_ENRAGED)
	QueenFx.shockwave(get_parent(), global_position, 2.2, &"red")
	ScreenFX.shake(3.0)
	for s in pack_nearby():
		s.enter_phase(new_phase)

func _set_palette_row(row: int) -> void:
	var mat := sprite.material_override as ShaderMaterial
	if mat == null:
		push_warning("%s: Sprite3D chưa có ShaderMaterial bảng màu" % name)
		return
	mat.set_shader_parameter(&"palette_row", row)

# =================== Lao (ScorpionChargeSkill gọi) ===================

func begin_drive(vel: Vector3) -> void:
	_drive_velocity = Vector2(vel.x, vel.z)
	face_direction(vel)

func end_drive() -> void:
	_drive_velocity = Vector2.ZERO
	stop_horizontal()

func _update_movement(delta: float) -> void:
	if _drive_velocity != Vector2.ZERO:
		velocity.x = _drive_velocity.x         # chạy sau fsm._update: State Attack có stop_horizontal()
		velocity.z = _drive_velocity.y
	super._update_movement(delta)

# =================== Về nhà, sinh lại ===================

func reset_at_home() -> void:
	super.reset_at_home()
	_charge_in = NO_ORDER

func reset_for_spawn() -> void:
	end_drive()
	_charge_in = NO_ORDER
	_volley_left = 0.0
	if stats:
		stats.remove_by_source(&"scorpion:rally")
	_set_palette_row(ROW_CALM)
	super.reset_for_spawn()
