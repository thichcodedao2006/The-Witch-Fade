class_name Companion
extends FlyingNPC

## Thực thể giao kèo: bay theo điểm neo trên đầu Player, không bị giết,
## không thuộc group "npc" (Karma).

## Tên Marker3D trong Player làm điểm neo. Không có thì neo vào chính Player.
@export var anchor_name := "CompanionAnchor"
@export var screen_notifier: VisibleOnScreenNotifier3D
## Ra khỏi màn hình liên tục bao lâu thì dịch chuyển (giây).
@export var offscreen_grace := 0.4
## Dự phòng khi notifier không báo được (camera chưa sẵn sàng…).
@export var hard_teleport_distance := 25.0
## (Tùy chọn) hiệu ứng khói khi hiện ra, ví dụ một scene OneShotEffect.
@export var appear_effect: PackedScene

@export_group("Bay")
## Hệ số bám: lớn = sát, nhỏ = trôi/trễ hơn.
@export var smoothing := 6.0
@export var max_speed := 14.0
@export var bob_height := 0.12
@export var bob_speed := 2.5

var _bob_t := 0.0
var _offscreen_time := 0.0
var _owner_char: BaseCharacter

func _ready() -> void:
	super._ready()
	add_to_group(&"companion")
	collision_layer = 0
	collision_mask = 0
	var player := get_tree().get_first_node_in_group(Constants.Groups.PLAYER) as Node3D
	if player:
		_owner_char = player as BaseCharacter
				# Tìm ở mọi cấp: Marker đặt trong Direction hay ngay dưới Player đều được
		var anchor := player.find_child(anchor_name, true, false) as Node3D
		if anchor == null:
			push_warning("Companion: không tìm thấy '%s' trong Player → neo vào chân Player" % anchor_name)
		start_following(anchor if anchor else player)
		teleport_to(follow_target.global_position, false)
	# Chuyển khu: màn đang tối, đặt thẳng về điểm neo thay vì bay ngang qua map
	EventBus.area_change_finished.connect(func(_p):
		if is_following(): teleport_to(follow_target.global_position, false))

func _physics_process(delta: float) -> void:
	if screen_notifier and not screen_notifier.is_on_screen():
		_offscreen_time += delta
	else:
		_offscreen_time = 0.0
	super._physics_process(delta)
	_bob_t += delta

func should_teleport(goal: Vector3) -> bool:
	return _offscreen_time >= offscreen_grace \
		or global_position.distance_to(goal) > hard_teleport_distance

func teleport_to(point: Vector3, with_effect := true) -> void:
	global_position = point
	velocity = Vector3.ZERO
	_offscreen_time = 0.0
	reset_physics_interpolation()
	if with_effect and appear_effect:
		var fx := appear_effect.instantiate() as Node3D
		get_parent().add_child(fx)
		fx.global_position = point
		
## Điểm cần tới: điểm neo + nhấp nhô.
func hover_goal() -> Vector3:
	return follow_target.global_position + Vector3.UP * sin(_bob_t * bob_speed) * bob_height

## Bay tới goal: càng xa càng nhanh, tối đa max_speed. move_and_slide() ở BaseCharacter lo phần còn lại.
func fly_toward(goal: Vector3) -> void:
	velocity = ((goal - global_position) * smoothing).limit_length(max_speed)

func flat_offset(goal: Vector3) -> float:
	return Vector2(goal.x - global_position.x, goal.z - global_position.z).length()

## Đã tới điểm neo: nhìn cùng hướng với Player (điểm neo đặt ở đâu trong Player cũng được).
func face_like_owner() -> void:
	if _owner_char:
		change_direction(_owner_char.direction)


## Talk / Idle gọi stop_moving() → giữ độ cao theo điểm neo.
func _keep_height() -> void:
	if is_following():
		_hover_y = follow_target.global_position.y + hover_height
	super._keep_height()
