class_name BaseCharacter
extends CharacterBody3D

## Quy ước hướng (giống file 1):
##  - Mặt trước của nhân vật là local +Z (Vector3.MODEL_FRONT).
##  - Camera topdown đặt ở phía +Z, nên yaw 0 là "down" (nhìn ra camera), PI là "up".
##  - Trong editor (View → Front / Numpad 1), đặt mọi node con của Direction
##    (hitbox, điểm bắn đạn, điểm cầm đồ…) lệch về phía +Z, tức là trước mặt sprite.
##  - Sprite3D nằm NGOÀI node Direction; việc lật trái/phải do animation _left/_right lo.
const DIRECTION_YAW: Dictionary = {
	"up": PI,
	"left": -PI / 2,
	"down": 0.0,
	"right": PI / 2,
}

## The opposite facing, used by turn_around().
const OPPOSITE_DIRECTION: Dictionary = {
	"up": "down",
	"down": "up",
	"left": "right",
	"right": "left",
}

const FALLBACK_MOVE_SPEED: float = 6.0

@export var gravity: float = 24.0
@export var direction: String = "down"
@export var sprint_multiplier: float = 1.6
@export var sprint_anim_scale: float = 1.2
@export_flags_3d_physics var target_hurt_mask := 16

var jump_speed: float = 12.0
var double_jump_speed: float = 15.0
var fsm: FSM = null
var current_animation = null
var count: int = 0
var coyote_time: float = 0.2
var is_sprinting: bool = false

## Tắt khi một state tự điều khiển trục Y (vd. Dash): không cộng trọng lực,
## nhưng move_and_slide() vẫn chạy bình thường.
var gravity_enabled: bool = true

@onready var sprite: Sprite3D = $Sprite3D
@onready var anim_player: AnimationPlayer = $AnimationPlayer
@onready var direction_node: Node3D = $Direction
@onready var stats: StatsComponent = get_node_or_null("StatsComponent")
@onready var health: HealthComponent = get_node_or_null("HealthComponent")
@onready var mana: ManaComponent = get_node_or_null("ManaComponent")
@onready var status: StatusComponent = get_node_or_null("StatusComponent")

var _next_animation = null
var _next_direction: String = "down"
var _played_direction: String = ""
var _move_lock_time: float = 0.0

func _ready() -> void:
	_next_direction = direction
	_apply_direction()
	if health:
		health.died.connect(_on_died)
	if stats:
		_sync_from_stats()
		stats.stat_changed.connect(_on_stat_changed)

func _sync_from_stats() -> void:
	if health:
		health.max_health = stats.get_value(Constants.Stat.MAX_HEALTH)
		health.reset()
	if mana:
		mana.max_mana = stats.get_value(Constants.Stat.MAX_MANA)
		mana.regen_per_second = stats.get_value(Constants.Stat.MANA_REGEN)
		mana.restore(mana.max_mana)
	
func _on_stat_changed(stat: Constants.Stat, value: float) -> void:
	match stat:
		Constants.Stat.MAX_HEALTH:
			if health: health.max_health = value
		Constants.Stat.MAX_MANA:
			if mana: mana.max_mana = value
		Constants.Stat.MANA_REGEN:
			if mana: mana.regen_per_second = value

func _physics_process(delta: float) -> void:
	_check_changed_animation()

	if fsm != null:
		fsm._update(delta)
	_update_movement(delta)
	_check_changed_direction()


func _update_movement(delta: float) -> void:
	# O frame dau tien truoc khi goi move_and_slide
	# is_on_fllor van la true nen neu de sau thi se bi reset bien count luon
	# Cach fix la cho ra sau move_and_slide
	if _move_lock_time > 0.0:
		_move_lock_time -= delta
	if is_movement_locked():
		velocity.x = 0.0
		velocity.z = 0.0
	if not is_on_floor():
		if gravity_enabled:
			velocity.y -= gravity * delta
		if count == 0:
			coyote_time -= delta
	move_and_slide()
	if is_on_floor():
		count = 0
		coyote_time = 0.2

# Pick the facing from the input vector: whichever axis is stronger wins
static func direction_from_input(input: Vector2) -> String:
	if absf(input.x) > absf(input.y):
		return "right" if input.x > 0.0 else "left"
	return "down" if input.y > 0.0 else "up"

## Hướng từ một vị trí tới vị trí khác: trục XZ nào chênh lệch lớn hơn thì thắng.
## Cùng quy ước với direction_from_input(): +X là "right", +Z là "down". Bỏ qua trục Y.
static func direction_to(from: Vector3, to: Vector3) -> String:
	var delta := to - from
	if absf(delta.x) > absf(delta.z):
		return "right" if delta.x > 0.0 else "left"
	return "down" if delta.z > 0.0 else "up"

## Vector hướng mặt trên mặt phẳng XZ. Mặt trước là local +Z (MODEL_FRONT),
## xoay quanh trục Y đúng bằng yaw của node Direction.
func forward() -> Vector3:
	return Vector3.MODEL_FRONT.rotated(Vector3.UP, DIRECTION_YAW[direction])

func turn_around() -> void:
	if _next_direction != direction:
		return
	_next_direction = OPPOSITE_DIRECTION[direction]

func is_left() -> bool:
	return direction == "left"

func is_right() -> bool:
	return direction == "right"

func turn_left() -> void:
	_next_direction = "left"

func turn_right() -> void:
	_next_direction = "right"

func turn_up() -> void:
	_next_direction = "up"

func turn_down() -> void:
	_next_direction = "down"

## Khóa di chuyển ngang trong N giây (thi triển skill, cái giá của tối thượng).
## Gọi nhiều lần thì giữ thời gian dài nhất.
## Khóa di chuyển trong seconds giây (thời gian ngắn nhất, không rút ngắn khóa đang có).
func lock_movement(seconds: float) -> void:
	var now := Time.get_ticks_msec() / 1000.0
	_move_lock_time = maxf(_move_lock_time, now + seconds)
	velocity.x = 0.0
	velocity.z = 0.0
	
## Mở khóa ngay (skill kết thúc sớm hơn dự kiến).
func unlock_movement() -> void:
	_move_lock_time = 0.0

func is_movement_locked() -> bool:
	return Time.get_ticks_msec() / 1000.0 < _move_lock_time

## Đang khóa thì không dùng skill khác.
func can_use_skills() -> bool:
	return not is_movement_locked() and (health == null or not health.is_dead)

func jump() -> void:
	if count == 0:
		velocity.y = jump_speed
	elif count == 1:
		velocity.y = double_jump_speed
	count += 1

func stop_move() -> void:
	velocity = Vector3.ZERO

# Stop horizontal movement, keep the falling velocity
func stop_horizontal() -> void:
	velocity.x = 0.0
	velocity.z = 0.0

func change_animation(new_animation: String) -> void:
	_next_animation = new_animation

## Chạy animation nếu tên không rỗng. Tên rỗng: giữ nguyên animation đang chạy.
func play_anim(anim_name: String) -> void:
	if anim_name != "":
		change_animation(anim_name)

func change_direction(new_direction: String) -> void:
	_next_direction = new_direction

# The actual animation name played on AnimationPlayer, e.g. "run" + "left" -> "run_left"
func get_animation_name() -> String:
	if current_animation == null:
		return ""
	return "%s_%s" % [current_animation, direction]

func restart_animation() -> void:
	if anim_player != null and current_animation != null:
		anim_player.stop()
		anim_player.play(get_animation_name())

func _check_changed_animation() -> void:
	var need_play: bool = false
	if _next_animation != current_animation:
		current_animation = _next_animation
		need_play = true
	# Changing facing must replay the animation too: each facing is its own animation
	if direction != _played_direction:
		_played_direction = direction
		need_play = true
	if need_play and anim_player != null and current_animation != null:
		anim_player.play(get_animation_name())

func _check_changed_direction() -> void:
	if _next_direction != direction:
		direction = _next_direction
		_on_changed_direction()
		_apply_direction()

## Xoay node Direction theo hướng hiện tại.
func _apply_direction() -> void:
	if direction_node != null:
		direction_node.rotation.y = DIRECTION_YAW[direction]

func set_sprinting(value: bool) -> void:
	if value == is_sprinting:
		return                                # control_moving() gọi hàm này mỗi frame
	is_sprinting = value
	if stats:
		if value:
			stats.add_modifier(Constants.Stat.MOVE_SPEED, Constants.ModifierOp.MULTIPLY,
				sprint_multiplier, &"move:sprint")
		else:
			stats.remove_by_source(&"move:sprint")
	if anim_player != null:
		anim_player.speed_scale = sprint_anim_scale if value else 1.0

func get_move_speed() -> float:
	if stats:
		return stats.get_value(Constants.Stat.MOVE_SPEED)   # đã gồm sprint và mọi buff/debuff
	# Trường hợp không có StatComponent thì xài tốc độ mặc định
	return FALLBACK_MOVE_SPEED * (sprint_multiplier if is_sprinting else 1.0)

func _on_changed_direction() -> void:
	pass
	
## Lớp con ghi đè để xử lý khi chết.
func _on_died() -> void:
	pass

func take_damage(amount: float, source: Node = null) -> void:
	if health:
		health.take_damage(amount, source)
	

## Điểm phát ra của skill: nằm trên hướng dir, quanh nhân vật.
## Độ cao và khoảng cách ra trước đo từ Marker3D point_name trong Direction,
## không có thì dùng "CastPoint", không có nữa thì cao 0,8 m, trước 0,4 m.
func get_cast_origin(point_name: StringName, dir: Vector3) -> Vector3:
	var height := 0.8
	var forward := 0.4
	var marker: Node3D = null
	for n in [point_name, &"CastPoint"]:
		if n != &"":
			marker = get_node_or_null(NodePath("Direction/" + String(n))) as Node3D
			if marker:
				break
	if marker:
		var offset := marker.global_position - global_position
		height = offset.y
		offset.y = 0.0
		forward = offset.length()
	return global_position + Vector3.UP * height + dir * forward
