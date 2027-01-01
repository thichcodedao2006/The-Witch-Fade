class_name Boar
extends LandEnemy

## Lợn cây: quái TRUNG TÍNH (EnemyData.aggression = NEUTRAL).
## - Bình thường: bờm rủ, mắt nâu (anim_idle). Bị đánh / bị đàn báo động: nổi giận
##   (anim_angry: bờm dựng, mắt đỏ) và phì khói (BOAR-02 snort). Về tới nhà thì bình tĩnh lại.
## - Đòn: hất nanh (EnemyMeleeSkill + vệt gore_arc), lao húc (BoarChargeSkill).
##
##   Direction
##   └── ChargeHitArea3D   vùng húc khi đang lao (HitArea3D, auto_hit_on_enter = false)

@export_group("Nổi giận")
## Animation đứng yên khi đang giận (thay anim_idle / anim_chase_still).
@export var anim_angry := "idle_angry"
## BOAR-02: phì khói khi nổi giận.
@export var snort_frames: SpriteFrames
@export var snort_anim: StringName = &"snort"
@export var vfx_pixel_size := 0.03125
## Đang giận mà đứng yên thì cứ chừng này giây phì khói một lần. 0 = chỉ phì lúc vừa nổi giận.
@export var snort_interval := 2.5

@export_group("Âm thanh")
## Lúc bình thường (chưa giận) thỉnh thoảng kêu ụt ịt: ngẫu nhiên trong khoảng này (giây). 0 = tắt.
@export var squeak_interval_min := 4.0
@export var squeak_interval_max := 9.0

@export_group("Quay mặt, lách vật cản")
## Hướng đi phải lệch hướng đang nhìn quá chừng này độ mới đổi sprite (mỗi hướng rộng 45°).
@export_range(22.5, 90.0) var turn_min_angle := 38.0
## Và phải lệch liên tục chừng này giây.
@export var face_settle_time := 0.12
## Giữ một hướng lách ít nhất chừng này giây.
@export var detour_hold := 0.4

## Vừa dò thấy trống thì chừng này giây sau mới dò lại: heo đi 3,5 m/s, mỗi lần dò trước mặt 2 m (đường đi) và 0,5 m (tường).
const PATH_RECHECK := 0.1
const WALL_RECHECK := 0.066

@onready var charge_hit_area: HitArea3D = get_node_or_null("Direction/ChargeHitArea3D") as HitArea3D

var _calm_idle := ""
var _calm_chase_still := ""
var _angry := false
var _snort_left := 0.0
var _squeak_left := 0.0
## Vận tốc ngang khi đang lao (BoarChargeSkill đặt). Ghi đè mọi lệnh dừng của state.
var _charge_velocity := Vector2.ZERO
## Bên đang lách vật cản: 1 hoặc -1.
var _detour_side := 1.0
var _detour_dir := Vector3.ZERO
var _detour_left := 0.0
var _path_left := 0.0
var _wall_left := 0.0
var _face_wait := 0.0

func _ready() -> void:
	_calm_idle = anim_idle
	_calm_chase_still = anim_chase_still
	_squeak_left = randf_range(0.5, squeak_interval_max)   # đàn heo không kêu cùng lúc
	super._ready()

func _physics_process(delta: float) -> void:
	super._physics_process(delta)
	_update_squeak(delta)
	if not _angry or snort_interval <= 0.0 or is_charging():
		return
	_snort_left -= delta
	if _snort_left <= 0.0 and Vector2(velocity.x, velocity.z).length() < 0.1:
		_snort()

# =================== Lách vật cản ===================

## Có cây / đá chắn ngay trước mặt thì đi chếch sang bên còn trống.
## Đã chọn hướng lách thì giữ detour_hold giây rồi mới xét lại, để không lắc giữa lách và đi thẳng.
func move_to_point(point: Vector3, arrive_distance := 0.3) -> bool:
	var to := point - global_position
	to.y = 0.0
	if to.length() <= arrive_distance + 0.5:
		_detour_left = 0.0
		return super.move_to_point(point, arrive_distance)
	var delta := get_physics_process_delta_time()
	_detour_left -= delta
	_path_left -= delta
	_wall_left -= delta
	if _path_left <= 0.0:
		if _detour_left <= 0.0 or not has_clear_path_to(global_position + _detour_dir):
			_detour_left = detour_hold if _pick_detour(to.normalized(), point) else 0.0
		_path_left = PATH_RECHECK
	if _detour_left > 0.0:
		super.move_to_point(global_position + _detour_dir * 2.0)
		return false
	return super.move_to_point(point, arrive_distance)

## Chọn hướng lách vào _detour_dir, ưu tiên bên đang lách. false: đường thẳng trống, hoặc bí mọi hướng.
func _pick_detour(dir: Vector3, point: Vector3) -> bool:
	if has_clear_path_to(point, 2.0):
		return false
	for side: float in [_detour_side, -_detour_side]:
		for deg: float in [45.0, 80.0]:
			var way := dir.rotated(Vector3.UP, deg_to_rad(deg) * side)
			if has_clear_path_to(global_position + way * 2.0):
				_detour_side = side
				_detour_dir = way
				return true
	return false

## Khi đi bộ, mặt có thể lệch hướng đi (chờ đủ góc mới quay) nên dò tường theo hướng đi, không theo mặt.
func is_touch_wall() -> bool:
	if is_charging() or _move_dir == Vector3.ZERO:
		return super.is_touch_wall()
	if _wall_left > 0.0:
		return false
	if not has_clear_path_to(global_position + _move_dir * 0.5):
		return true                          # đang bị chặn thì dò mỗi nhịp, để tường mất là đi tiếp ngay
	_wall_left = WALL_RECHECK
	return false

# =================== Quay mặt ===================

## Chỉ đổi hướng sprite khi hướng mới lệch quá turn_min_angle so với hướng đang nhìn
## và giữ như vậy face_settle_time giây (giống NPC). force = true: quay ngay (lao húc).
func face_direction(dir: Vector3, force := false) -> void:
	dir.y = 0.0
	if dir.length() <= 0.01:
		return
	if force:
		_face_wait = 0.0
		super.face_direction(dir)
		return
	if rad_to_deg(forward().angle_to(dir)) < turn_min_angle:
		_face_wait = 0.0
		return
	_face_wait += get_physics_process_delta_time()
	if _face_wait >= face_settle_time:
		_face_wait = 0.0
		super.face_direction(dir)

# =================== Nổi giận ===================

func _on_hit_received(result: DamageResult, dealt: float) -> void:
	super._on_hit_received(result, dealt)
	_sync_angry()

func alert(new_target: Node3D) -> void:
	super.alert(new_target)
	_sync_angry()

## Đã nổi giận thì dí người chơi tới chết: không bỏ đuổi vì xa (lose_range), không về nhà (leash).
## Chase vẫn bỏ khi mục tiêu chết / mất (cutscene bảo vệ người chơi).
func has_lost_target() -> bool:
	return false if _angry else super.has_lost_target()

func is_too_far_from_home() -> bool:
	return false if _angry else super.is_too_far_from_home()

func reset_at_home() -> void:
	super.reset_at_home()
	_sync_angry()

func _sync_angry() -> void:
	var on := is_hostile and not (health and health.is_dead)
	if on == _angry:
		return
	_angry = on
	anim_idle = anim_angry if on else _calm_idle
	anim_chase_still = anim_angry if on else _calm_chase_still
	if on:
		_snort()

func is_angry() -> bool:
	return _angry

func _snort() -> void:
	_snort_left = snort_interval
	if snort_frames == null or not is_inside_tree():
		return
	var head := get_node_or_null("HeadPoint") as Node3D
	var pos := head.global_position if head else global_position + Vector3.UP
	Vfx.spawn_once(get_parent(), snort_frames, snort_anim, pos + forward() * 0.4, vfx_pixel_size)

## Kêu ụt ịt lúc bình thường (pig_squeak). Giận / chết thì thôi.
func _update_squeak(delta: float) -> void:
	if _angry or squeak_interval_max <= 0.0 or (health and health.is_dead):
		return
	_squeak_left -= delta
	if _squeak_left > 0.0:
		return
	_squeak_left = randf_range(squeak_interval_min, squeak_interval_max)
	AudioManager.play_at(&"boar_squeak", global_position)

# =================== Lao húc (BoarChargeSkill gọi) ===================

func begin_charge(vel: Vector3) -> void:
	if _charge_velocity == Vector2.ZERO:
		AudioManager.play_at(&"boar_angry", global_position)   # tiếng rống khi lao đi
	_charge_velocity = Vector2(vel.x, vel.z)
	face_direction(vel, true)

func end_charge() -> void:
	_charge_velocity = Vector2.ZERO
	stop_horizontal()

func is_charging() -> bool:
	return _charge_velocity != Vector2.ZERO

## Đang ở state Attack (bị đánh khựng / choáng / chết thì đòn lao phải dừng).
func is_attacking() -> bool:
	return fsm != null and fsm.current_state == fsm.states.get("attack") \
		and not (health and health.is_dead)

func _update_movement(delta: float) -> void:
	if is_charging():
		velocity.x = _charge_velocity.x   # chạy sau fsm._update: State Attack có stop_horizontal()
		velocity.z = _charge_velocity.y
	super._update_movement(delta)

# =================== Sinh lại ===================

func reset_for_spawn() -> void:
	end_charge()
	super.reset_for_spawn()
	_sync_angry()
