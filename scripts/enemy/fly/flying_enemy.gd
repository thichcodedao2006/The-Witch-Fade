class_name FlyingEnemy
extends EnemyCharacter

## Quái bay (Ong rừng, Ong chúa): không trọng lực, giữ độ cao bằng 2 tia trong Direction.
##
##   Direction
##   ├── FrontRayCast3D   vật cản phía trước, đặt THẤP ngang đáy thân. target ~ (0, 0, 1.6), mask = world
##   └── DownRayCast3D    mặt đất dưới thân. position ~ (0, 0.5, 0), target ~ (0, -6, 0), mask = world
##
## Độ cao bay = cao nhất trong:
##   - mặt đất dưới thân;
##   - tầng đang leo: tia trước đụng vật cản → leo từng tầng GridMap (tối đa max_climb_levels);
##   - mặt sàn của mục tiêu đang đuổi: mục tiêu lên cao thì bay lên theo, không chờ đụng vật cản.
## Vật cản cao quá max_climb_levels tầng = tường: đi tuần thì kết thúc chặng, đuổi / về nhà thì men tường.
## Kiểu 2.5D: THÂN, HurtArea, HitArea ở thấp để đạn bay ngang trúng được;
## độ cao "nhìn thấy" nằm ở offset Sprite3D và animation (chỉnh trong Editor).

## Trong stuck_time_limit giây mà đi được ít hơn chừng này (mét) thì tính là kẹt.
const STUCK_MOVE := 0.3
## Tốc độ tối thiểu khi phanh gần đích (m/s), để chắc chắn tới nơi chứ không nhích mãi.
const ARRIVE_MIN_SPEED := 0.8

const SEPARATION_GROUP := &"flying_enemy_separation"
## Mỗi SEPARATION_REST giây mới dò lại các con trong bán kính giãn đàn cộng chừng này mét: lao tới nhanh nhất cũng chưa kịp áp
## sát trong khoảng đó.
const SEPARATION_CLEAR := 3.0
const SEPARATION_REST := 0.12

@export_group("Độ cao")
## Khoảng cách từ mặt đất tới chân thân (mét). Giữ nhỏ để HurtArea còn phủ độ cao của đạn.
@export var hover_height := 0.2
## Độ nhanh bám về độ cao mục tiêu.
@export var height_follow := 6.0
## Tốc độ lên / xuống tối đa (m/s).
@export var max_vertical_speed := 8.0

@export_group("Leo vật cản")
## Chiều cao một tầng địa hình = cell_size.y của GridMap (mặc định 2).
@export var level_height := 2.0
## Leo tối đa mấy tầng so với mặt đất dưới thân. Cao hơn là tường.
@export var max_climb_levels := 1
## Leo hết max_climb_levels tầng mà tia trước vẫn đụng (hàng rào, bậc thấp trên đỉnh tầng):
## leo tiếp từng nấc climb_step, tối đa thêm chừng này mét, cho tới khi tia trước hết đụng.
## Cao hơn nữa mới tính là tường. 0 = tắt (như cũ).
@export var climb_extra_height := 0.0
## Mỗi nấc leo thêm (mét) trong phần climb_extra_height.
@export var climb_step := 0.5
## Tia trước hết đụng rồi vẫn giữ độ cao đã leo thêm chừng này giây (để kịp bay qua mép).
@export var climb_hold := 0.6
## Đi tuần có leo không. false: tia trước đụng gì cũng coi là tường, chọn điểm khác.
@export var climb_on_patrol := false

@export_group("Đuổi theo độ cao")
## Mục tiêu gần hơn khoảng này (mét, phương ngang) thì bay lên ngang mặt sàn của mục tiêu. 0 = tắt.
@export var match_target_height_range := 6.0

@export_group("Bay")
## Gia tốc ngang (m/s²). Nhỏ: trôi, lượn vòng rộng. Lớn: đổi hướng gắt.
@export var acceleration := 14.0
## Không tiến được bao lâu thì coi là kẹt (giây).
@export var stuck_time_limit := 0.8

@export_group("Giãn đàn")
## Hai con quái bay gần nhau hơn khoảng này thì đẩy nhau ra (mét).
@export var separation_radius := 1.2
## Độ mạnh lực đẩy, tính theo tỉ lệ tốc độ bay (0 = tắt).
@export_range(0.0, 2.0) var separation_strength := 0.8

var front_ray: RayCast3D
var down_ray: RayCast3D

var _ground_y := 0.0
var _climb_y := -INF
var _climb_until := 0.0
var _target_floor_y := -INF
var _target_ref: Node3D = null
var _braking := false

# Tường
var _wall_ahead := false
var _wall_normal := Vector3.ZERO
var _wall_time := -INF
var _follow_sign := 0.0

# Giãn đàn: những con ở gần, dùng tới bước vật lý _near_until thì dò lại
var _near: Array[FlyingEnemy] = []
var _near_until := -1

# Kẹt
var _stuck_anchor := Vector3.ZERO
var _stuck_time := 0.0
var _flips := 0
var _last_move_time := -INF

func _ready() -> void:
	gravity_enabled = false
	# Quái bay: mọi va chạm là tường, trượt dọc vách khi đang bay lên
	motion_mode = CharacterBody3D.MOTION_MODE_FLOATING
	front_ray = get_node_or_null("Direction/FrontRayCast3D")
	down_ray = get_node_or_null("Direction/DownRayCast3D")
	_ground_y = global_position.y          # coi chỗ đặt trong map là mặt đất ban đầu
	_stuck_anchor = global_position
	add_to_group(SEPARATION_GROUP)
	super._ready()

# =================== Di chuyển ===================

## Bay về phía point, tăng tốc dần, men tường, tránh đồng loại. Trả về true khi đã tới nơi.
func move_to_point(point: Vector3, arrive_distance := 0.3) -> bool:
	if not can_move():
		stop_horizontal()                  # bị Trói / khóa: dừng ngay, không trôi
		_braking = false
		return false
	var to := point - global_position
	to.y = 0.0
	if to.length() <= arrive_distance:
		stop_moving()
		return true
	_braking = false
	var delta := get_physics_process_delta_time()
	_track_stuck(delta)
	var dir := _follow_wall(to.normalized())
	var speed := get_move_speed()
	# Gần đích thì chậm dần (phanh kịp với acceleration): dừng đúng chỗ, không trôi lố vào người chơi
	var brake_speed := sqrt(2.0 * acceleration * (to.length() - arrive_distance))
	speed = minf(speed, maxf(brake_speed, ARRIVE_MIN_SPEED))
	var desired := (dir + _separation() * separation_strength) * speed
	desired = desired.limit_length(speed)
	_steer(Vector2(desired.x, desired.z), delta)
	face_direction(to)                     # luôn nhìn về đích: tia trước còn đụng tường là còn phải men
	return false

## Phanh dần trong _update_movement() thay vì khựng lại.
func stop_moving() -> void:
	_braking = true
	_reset_stuck()

## Đi tuần: tia trước thấy tường là thôi chặng này (Patrol về Idle rồi chọn điểm khác).
## Đuổi / về nhà: men tường, chỉ chịu là bị chặn khi kẹt thật.
func is_path_blocked() -> bool:
	if _is_patrolling():
		return _wall_ahead or _stuck_time > stuck_time_limit
	return _stuck_time > stuck_time_limit

## Quái bay không có trạng thái "bị hất lên chờ chạm đất" (state Hurt dùng).
func is_airborne() -> bool:
	return false

func is_flying() -> bool:
	return true

## Điểm đi lòng vòng: vừa đâm tường thì ưu tiên hướng quay lưng lại bức tường đó.
func random_wander_point() -> Vector3:
	if data == null or data.wander_radius <= 0.0:
		return home_position
	var recent_wall := _now() - _wall_time < 3.0
	var best := home_position
	var best_score := -INF
	for i in 6:
		var p := super.random_wander_point()
		var to := p - global_position
		to.y = 0.0
		if to.length() < 1.0:
			continue
		var score := randf()
		if recent_wall:
			score += to.normalized().dot(_wall_normal) * 2.0
		if score > best_score:
			best_score = score
			best = p
	return best

## Chạy mỗi frame vật lý, trước move_and_slide() của BaseCharacter.
func _update_movement(delta: float) -> void:
	if not (health and health.is_dead):    # Dead tự tắt va chạm và đặt velocity = 0
		_read_ground()
		_read_front()
		_read_target_floor()
		var want := _ground_y
		if _now() < _climb_until:
			want = maxf(want, _climb_y)
		if _target_floor_y > -INF:
			want = maxf(want, _target_floor_y)
		velocity.y = clampf((want + hover_height - global_position.y) * height_follow,
			-max_vertical_speed, max_vertical_speed)
		if _braking:
			_steer(Vector2.ZERO, delta)
	super._update_movement(delta)

# =================== Đọc tia ===================

func _read_ground() -> void:
	if down_ray and down_ray.is_colliding():
		_ground_y = down_ray.get_collision_point().y
	# Không chạm gì (đang ở trên vực): giữ độ cao cũ, bay ngang qua.

## PA1: tia trước đụng vật cản → leo từng tầng; hết tầng mà vẫn đụng thì leo tiếp từng nấc nhỏ
## (climb_extra_height, vd. hàng rào trên đỉnh tầng); leo tối đa rồi vẫn đụng (hoặc không được leo) → tường.
func _read_front() -> void:
	_wall_ahead = false
	if front_ray == null or not front_ray.is_colliding():
		if _now() - _wall_time > 1.0:
			_follow_sign = 0.0             # rời tường đủ lâu: lần sau chọn lại bên men
		return
	var n := front_ray.get_collision_normal()
	n.y = 0.0
	if n.length() < 0.3:
		return                             # dốc thoai thoải: DownRayCast3D tự lo
	n = n.normalized()

	var now := _now()
	var can_climb := max_climb_levels > 0 and (climb_on_patrol or not _is_patrolling())
	if can_climb:
		var level_cap := _ground_y + level_height * max_climb_levels
		var cap := level_cap + maxf(climb_extra_height, 0.0)
		var climbing := now < _climb_until
		var reached := global_position.y >= _climb_y + hover_height - 0.1
		if not climbing:
			_climb_y = _ground_y + level_height          # bắt đầu leo 1 tầng
		elif reached and _climb_y < level_cap - 0.01:
			_climb_y = minf(_climb_y + level_height, level_cap) # lên tới rồi vẫn đụng: thêm 1 tầng
		elif reached and _climb_y < cap - 0.01:
			_climb_y = minf(_climb_y + maxf(climb_step, 0.1), cap) # hết tầng vẫn đụng: nhích thêm 1 nấc
		elif reached:
			_wall_ahead = true                           # leo tối đa vẫn đụng: tường
		_climb_until = now + climb_hold
	else:
		_wall_ahead = true

	if _wall_ahead:
		_wall_normal = n
		_wall_time = now

## PA2: theo mặt sàn của mục tiêu. Chỉ cập nhật khi mục tiêu đứng trên sàn (nhảy lên không tính).
func _read_target_floor() -> void:
	if match_target_height_range <= 0.0 or not has_valid_target() \
			or distance_to_target() > match_target_height_range:
		_target_floor_y = -INF
		_target_ref = null
		return
	var body := target as CharacterBody3D
	if target != _target_ref:
		_target_ref = target
		_target_floor_y = target.global_position.y
	elif body == null or body.is_on_floor():
		_target_floor_y = target.global_position.y

# =================== Men tường / kẹt ===================

## Tường chắn giữa mình và đích: bay dọc tường (hơi tách ra), giữ một bên cho tới khi qua được.
func _follow_wall(dir: Vector3) -> Vector3:
	if not _wall_ahead or dir.dot(_wall_normal) >= 0.0:
		return dir
	var t := _wall_normal.cross(Vector3.UP)
	if _follow_sign == 0.0:
		_follow_sign = 1.0 if t.dot(dir) >= 0.0 else -1.0
	return (t * _follow_sign + _wall_normal * 0.25).normalized()

func _track_stuck(delta: float) -> void:
	var now := _now()
	if now - _last_move_time > 0.25:       # vừa bắt đầu di chuyển lại sau một lúc
		_reset_stuck()
	_last_move_time = now
	if global_position.distance_to(_stuck_anchor) > STUCK_MOVE:
		_reset_stuck()
		return
	_stuck_time += delta
	# Men một bên mà vẫn kẹt (góc tường): đổi sang bên kia
	if _follow_sign != 0.0 and _stuck_time > stuck_time_limit * 0.5 * (_flips + 1):
		_follow_sign = -_follow_sign
		_flips += 1

func _reset_stuck() -> void:
	_stuck_anchor = global_position
	_stuck_time = 0.0
	_flips = 0

func _is_patrolling() -> bool:
	return fsm != null and fsm.current_state == fsm.states.get("patrol")

func _now() -> float:
	return Time.get_ticks_msec() / 1000.0

# =================== Nội bộ ===================

func _steer(target_xz: Vector2, delta: float) -> void:
	var v := Vector2(velocity.x, velocity.z).move_toward(target_xz, acceleration * delta)
	velocity.x = v.x
	velocity.z = v.y

## Hướng đẩy ra khỏi các quái bay đang ở quá gần (càng gần đẩy càng mạnh).
func _separation() -> Vector3:
	if separation_strength <= 0.0:
		return Vector3.ZERO
	if Engine.get_physics_frames() >= _near_until:
		_find_near()
	var push := Vector3.ZERO
	var here := global_position
	for other in _near:
		if not is_instance_valid(other) or not other.is_inside_tree() or (other.health and other.health.is_dead):
			continue
		var d := here - other.global_position
		d.y = 0.0
		var dist := d.length()
		if dist > 0.001 and dist < separation_radius:
			push += d / dist * (1.0 - dist / separation_radius)
	return push

func _find_near() -> void:
	_near.clear()
	_near_until = Engine.get_physics_frames() + roundi(SEPARATION_REST * Engine.physics_ticks_per_second)
	var here := global_position
	var reach2 := (separation_radius + SEPARATION_CLEAR) ** 2
	for n in get_tree().get_nodes_in_group(SEPARATION_GROUP):
		var other := n as FlyingEnemy
		if other == null or other == self:
			continue
		var d := here - other.global_position
		d.y = 0.0
		if d.length_squared() <= reach2:
			_near.append(other)

# =================== Sinh lại ===================

func reset_for_spawn() -> void:
	super.reset_for_spawn()
	_ground_y = global_position.y
	_climb_y = -INF
	_climb_until = 0.0
	_target_floor_y = -INF
	_target_ref = null
	_near_until = -1
	_braking = false
	_wall_ahead = false
	_wall_time = -INF
	_follow_sign = 0.0
	_last_move_time = -INF
	_reset_stuck()
