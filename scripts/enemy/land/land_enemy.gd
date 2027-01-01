# res://enemies/core/land_enemy.gd
class_name LandEnemy
extends EnemyCharacter

## Quái đi trên đất: có trọng lực, dừng lại trước tường và mép vực.
##
##   Direction
##   ├── FrontRayCast3D   đụng tường chưa? (target ~ (0, 0, 0.8), mask = world)
##   └── DownRayCast3D    phía trước còn đất không? (đặt lệch +Z, target ~ (0, -1.2, 0))
##
## Thêm:
## - Quay đầu: đi tuần mà bị chặn (tường / vực) thì nhớ hướng đó, chặng sau chọn điểm ở nửa NGƯỢC LẠI
##   và chỉ đứng chờ ngắn (quick_turn).
## - Chặn rơi mép: mọi vận tốc ngang (đẩy lùi, lao húc, trượt…) đều được dò đất theo ĐÚNG hướng đang
##   trượt (không phụ thuộc hướng mặt như DownRayCast3D). Phía trước hụt đất thì triệt tiêu vận tốc ngang.

@export_group("Chặn rơi mép")
## Bật chặn rơi khỏi mép cho mọi vận tốc ngang. Boss (data.is_boss) luôn bỏ qua.
@export var ledge_guard := true
## Dò đất cách thân chừng này mét theo hướng đang trượt.
@export var ledge_probe_ahead := 1.0
## Đất phía trước thấp hơn chân quá chừng này mét thì coi là vực.
@export var ledge_max_drop := 1.0

@export_group("Tách đàn")
## Quái đất đứng gần nhau hơn khoảng này (mét, tính ngang) thì tự đẩy nhẹ ra. 0 = tắt.
@export var separation_radius := 1.8
## Tốc độ đẩy ra tối đa (m/s) khi hai con chồng khít lên nhau.
@export var separation_speed := 1.6

const SEPARATION_GROUP := &"land_enemy_separation"
## Không có con nào trong bán kính tách đàn cộng chừng này mét thì nghỉ dò SEPARATION_REST giây: lao tới nhanh nhất cũng chưa
## kịp áp sát trong khoảng đó.
const SEPARATION_CLEAR := 2.0
const SEPARATION_REST := 0.12
## Danh sách quái đất, cả đàn dùng chung trong một bước vật lý (hỏi cây scene một lần thay vì mỗi con một lần).
static var _pack: Array[Node] = []
static var _pack_step := -1
var _separation_wait := 0
## Những con trong bán kính tách đàn cộng SEPARATION_CLEAR, dò lại mỗi SEPARATION_REST giây. Đàn chen nhau (hang heo) phải tản mỗi
## nhịp, nhưng chỉ xét các con này chứ không duyệt mọi quái đất trên map.
var _near: Array[LandEnemy] = []
var _near_wait := 0

var front_ray_cast: RayCast3D
var down_ray_cast: RayCast3D

## Hướng (ngang, đã chuẩn hoá) vừa bị chặn khi đi tuần. ZERO = không có.
var _blocked_dir := Vector3.ZERO
## Hướng đang đi trong move_to_point (để biết bị chặn theo hướng nào).
var _move_dir := Vector3.ZERO

func _ready() -> void:
	gravity_enabled = true
	set_collision_mask_value(Constants.Layers.SKILL_WALL, true)   # bị khối cản của skill chặn (Rễ Trói)
	front_ray_cast = get_node_or_null("Direction/FrontRayCast3D")
	down_ray_cast = get_node_or_null("Direction/DownRayCast3D")
	add_to_group(SEPARATION_GROUP)
	super._ready()

func is_touch_wall() -> bool:
	return front_ray_cast != null and front_ray_cast.is_colliding()

func is_can_fall() -> bool:
	return down_ray_cast != null and not down_ray_cast.is_colliding()

func is_path_blocked() -> bool:
	return is_touch_wall() or is_can_fall()

## Đi bộ về phía point; phía trước là tường hoặc vực thì dừng lại.
func move_to_point(point: Vector3, arrive_distance := 0.3) -> bool:
	var to := point - global_position
	to.y = 0.0
	if to.length() > 0.01:
		_move_dir = to.normalized()
	var arrived := super.move_to_point(point, arrive_distance)
	if not arrived and is_path_blocked():
		stop_moving()
	return arrived

# =================== Quay đầu khi bị chặn ===================

## State Patrol gọi khi chặng đi bị chặn: nhớ hướng để chặng sau đi ngược lại.
func on_path_blocked() -> void:
	if _move_dir != Vector3.ZERO:
		_blocked_dir = _move_dir
		quick_turn = true

## Điểm đi lòng vòng: vừa bị chặn thì chọn điểm ở nửa ngược với hướng bị chặn.
func random_wander_point() -> Vector3:
	if _blocked_dir == Vector3.ZERO:
		return super.random_wander_point()
	var away := -_blocked_dir
	_blocked_dir = Vector3.ZERO
	for i in 10:
		var p := super.random_wander_point()
		var d := p - global_position
		d.y = 0.0
		if d.length() > 1.5 and d.normalized().dot(away) > 0.3:
			return p
	# Không tìm được (nhà ở phía bị chặn…): lùi thẳng ra sau, lệch ngẫu nhiên ±60°.
	var dir := away.rotated(Vector3.UP, randf_range(-PI / 3.0, PI / 3.0))
	var dist := clampf(data.wander_radius if data else 3.0, 2.0, 4.0)
	return global_position + dir * dist

# =================== Chặn rơi khỏi mép ===================

func _update_movement(delta: float) -> void:
	if _ledge_ahead():
		velocity.x = 0.0
		velocity.z = 0.0
	super._update_movement(delta)
	_apply_separation(delta)

## Phía trước theo hướng vận tốc ngang có phải vực không.
func _ledge_ahead() -> bool:
	if not ledge_guard or is_launching() or not is_on_floor():
		return false
	if data and data.is_boss:
		return false
	var h := Vector3(velocity.x, 0.0, velocity.z)
	if h.length() < 0.1:
		return false
	return _no_ground_toward(h.normalized(), ledge_probe_ahead)

var _ledge_ray: PhysicsRayQueryParameters3D     # dùng lại cho mọi lần dò

## Cách thân `ahead` mét theo hướng dir (ngang, đã chuẩn hoá) có hụt đất không.
func _no_ground_toward(dir: Vector3, ahead: float) -> bool:
	if _ledge_ray == null:
		_ledge_ray = PhysicsRayQueryParameters3D.new()
		_ledge_ray.collision_mask = 1 << (Constants.Layers.WORLD - 1)
		_ledge_ray.exclude = [get_rid()]
	var probe := global_position + dir * ahead
	_ledge_ray.from = probe + Vector3.UP * 0.5
	_ledge_ray.to = probe + Vector3.DOWN * ledge_max_drop
	return get_world_3d().direct_space_state.intersect_ray(_ledge_ray).is_empty()

# =================== Tách đàn ===================

## Đẩy nhẹ ra khỏi các quái đất khác đang đứng quá sát (không áp dụng khi đang đánh / bị khóa /
## chết / bị hất, để không lệch hướng đòn lao húc…). Dịch thẳng vị trí bằng move_and_collide, không
## cộng vào velocity (state Idle không reset velocity mỗi khung → sẽ bị cộng dồn).
## Hướng đẩy ra là vực thì không đẩy.
func _apply_separation(delta: float) -> void:
	if _separation_wait > 0:
		_separation_wait -= 1
		return
	if separation_radius <= 0.0 or not is_on_floor() or is_launching() or is_movement_locked():
		return
	if (health and health.is_dead) or (data and data.is_boss):
		return
	if fsm and fsm.current_state == fsm.states.get("attack"):
		return
	_near_wait -= 1
	if _near_wait <= 0:
		_find_near()
		if _near.is_empty():
			_separation_wait = roundi(SEPARATION_REST * Engine.physics_ticks_per_second)
			return
		_near_wait = roundi(SEPARATION_REST * Engine.physics_ticks_per_second)
	var push := Vector3.ZERO
	var r2 := separation_radius * separation_radius
	var here := global_position
	for other in _near:
		if not is_instance_valid(other) or not other.is_inside_tree():
			continue
		var d := here - other.global_position
		if absf(d.y) > 2.0:
			continue
		d.y = 0.0
		var l2 := d.length_squared()
		if l2 >= r2 or (other.health and other.health.is_dead):
			continue
		if l2 < 0.0001:                       # trùng khít: tách theo hướng ngẫu nhiên ổn định
			d = Vector3.RIGHT.rotated(Vector3.UP, float(get_instance_id() % 628) / 100.0)
			l2 = 0.0001
		var l := sqrt(l2)
		push += d / l * (1.0 - l / separation_radius)
	if push == Vector3.ZERO:
		return
	push = push.limit_length(1.0) * separation_speed
	if ledge_guard and _no_ground_toward(push.normalized(), ledge_probe_ahead):
		return
	move_and_collide(push * delta)
	# Gói điện thoại: chỉ bị đẩy nhích trên mặt đất thì coi như vẫn đứng yên, khỏi tính trượt va chạm mỗi nhịp
	# (_is_resting vẫn dò lại đất mỗi REST_RECHECK giây).
	if MobileWeb.active() and velocity.is_zero_approx():
		_rest_position = global_position

func _find_near() -> void:
	_near.clear()
	if _pack_step != Engine.get_physics_frames():
		_pack_step = Engine.get_physics_frames()
		_pack = get_tree().get_nodes_in_group(SEPARATION_GROUP)
	var here := global_position
	var reach2 := (separation_radius + SEPARATION_CLEAR) ** 2
	for n in _pack:
		if n == self or not is_instance_valid(n):
			continue
		var other := n as LandEnemy
		if other == null or not other.is_inside_tree() or (other.health and other.health.is_dead):
			continue
		var d := here - other.global_position
		d.y = 0.0
		if d.length_squared() <= reach2:
			_near.append(other)

func reset_for_spawn() -> void:
	_blocked_dir = Vector3.ZERO
	quick_turn = false
	super.reset_for_spawn()
