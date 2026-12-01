class_name FlyingEnemy
extends EnemyCharacter

## Quái bay (Ong rừng, Ong chúa): không trọng lực, giữ thân cách mặt đất một khoảng cố định,
## bay ngang qua vực, chỉ bị tường chặn. Bay có quán tính và tự giãn ra khỏi đồng loại.
## Kiểu 2.5D: THÂN, HurtArea, HitArea ở thấp để đạn bay ngang trúng được;
## độ cao "nhìn thấy" nằm ở offset Sprite3D và animation (chỉnh trong Editor).

@export_group("Độ cao")
## Khoảng cách từ mặt đất tới chân thân (mét). Giữ nhỏ để HurtArea còn phủ độ cao của đạn.
@export var hover_height := 0.2
## Độ nhanh bám về độ cao mục tiêu.
@export var height_follow := 6.0
## Độ dài tia dò mặt đất bên dưới (mét).
@export var ground_probe := 6.0
@export_flags_3d_physics var ground_mask := 1

@export_group("Bay")
## Gia tốc ngang (m/s²). Nhỏ: trôi, lượn vòng rộng. Lớn: đổi hướng gắt.
@export var acceleration := 14.0

@export_group("Giãn đàn")
## Hai con quái bay gần nhau hơn khoảng này thì đẩy nhau ra (mét).
@export var separation_radius := 1.2
## Độ mạnh lực đẩy, tính theo tỉ lệ tốc độ bay (0 = tắt).
@export_range(0.0, 2.0) var separation_strength := 0.8

var _ground_y := 0.0
var _braking := false

func _ready() -> void:
	gravity_enabled = false
	_ground_y = global_position.y          # coi chỗ đặt trong map là mặt đất ban đầu
	super._ready()

# =================== Di chuyển ===================

## Bay về phía point, tăng tốc dần, có tránh đồng loại. Trả về true khi đã tới nơi.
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
	var speed := get_move_speed()
	var desired := (to.normalized() + _separation() * separation_strength) * speed
	desired = desired.limit_length(speed)
	_steer(Vector2(desired.x, desired.z), get_physics_process_delta_time())
	face_direction(to)
	return false

## Phanh dần trong _update_movement() thay vì khựng lại.
func stop_moving() -> void:
	_braking = true

## Quái bay chỉ bị tường chặn, không bị mép vực chặn.
func is_path_blocked() -> bool:
	return is_on_wall()

## Quái bay không có trạng thái "bị hất lên chờ chạm đất" (state Hurt dùng).
func is_airborne() -> bool:
	return false

## Chạy mỗi frame vật lý, trước move_and_slide() của BaseCharacter.
func _update_movement(delta: float) -> void:
	if not (health and health.is_dead):    # Dead tự tắt va chạm và đặt velocity = 0
		_probe_ground()
		velocity.y = (_ground_y + hover_height - global_position.y) * height_follow
		if _braking:
			_steer(Vector2.ZERO, delta)
	super._update_movement(delta)

# =================== Nội bộ ===================

func _steer(target_xz: Vector2, delta: float) -> void:
	var v := Vector2(velocity.x, velocity.z).move_toward(target_xz, acceleration * delta)
	velocity.x = v.x
	velocity.z = v.y

## Hướng đẩy ra khỏi các quái bay đang ở quá gần (càng gần đẩy càng mạnh).
func _separation() -> Vector3:
	if separation_strength <= 0.0:
		return Vector3.ZERO
	var push := Vector3.ZERO
	for n in get_tree().get_nodes_in_group(Constants.Groups.ENEMY):
		var other := n as FlyingEnemy
		if other == null or other == self or (other.health and other.health.is_dead):
			continue
		var d := global_position - other.global_position
		d.y = 0.0
		var dist := d.length()
		if dist > 0.001 and dist < separation_radius:
			push += d / dist * (1.0 - dist / separation_radius)
	return push

func _probe_ground() -> void:
	var from := global_position + Vector3.UP * 0.5
	var query := PhysicsRayQueryParameters3D.create(
		from, from + Vector3.DOWN * ground_probe, ground_mask, [get_rid()])
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if not hit.is_empty():
		_ground_y = hit.position.y
	# Không chạm gì (đang ở trên vực): giữ độ cao cũ, bay ngang qua.
