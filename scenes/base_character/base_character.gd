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
	"up_right": 3.0 * PI / 4.0,
	"right": PI / 2.0,
	"down_right": PI / 4.0,
	"down": 0.0,
	"down_left": -PI / 4.0,
	"left": -PI / 2.0,
	"up_left": -3.0 * PI / 4.0,
}

const OPPOSITE_DIRECTION: Dictionary = {
	"up": "down", "down": "up", "left": "right", "right": "left",
	"up_left": "down_right", "down_right": "up_left",
	"up_right": "down_left", "down_left": "up_right",
}

## Theo góc Vector2.angle() (+y là xuống màn hình), mỗi ô 45°, bắt đầu từ "right".
const DIRECTIONS_8: Array[String] = [
	"right", "down_right", "down", "down_left", "left", "up_left", "up", "up_right",
]

## Thiếu animation chéo thì thử các hướng thẳng này (ưu tiên ngang).
const DIAGONAL_FALLBACK: Dictionary = {
	"up_left": ["left", "up"], "up_right": ["right", "up"],
	"down_left": ["left", "down"], "down_right": ["right", "down"],
}

## Thư viện không có animation này thì dùng animation thay thế (để không báo lỗi).
const ANIM_FALLBACK: Dictionary = {
	"run": "walk", "walk": "run", "sprint": "walk",
	"jump": "idle", "fall": "idle", "hurt": "idle",
	"wall_cling": "idle", "dead": "idle",
}

const FALLBACK_MOVE_SPEED: float = 6.0

@export var gravity: float = 24.0
@export var direction: String = "down"
## Bật nếu bộ animation có đủ 8 hướng (Player, Owl). Tắt: làm tròn về 4 hướng như cũ.
@export var use_8_directions: bool = false
@export var sprint_multiplier: float = 1.6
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
@onready var stamina: StaminaComponent = get_node_or_null("StaminaComponent")

var _next_animation = null
var _next_direction: String = "down"
var _played_direction: String = ""
var _move_lock_time: float = 0.0
var _missing_warned: Dictionary = {}
var _force_replay := false
var _overlay_anim := ""
var _overlay_until := 0.0
## Đang ngủ vì ở xa người chơi (DistanceSleep).
var _asleep := false

## Đứng yên trên mặt đất thì không tính va chạm ở mọi bước vật lý (một phần tư thời gian của mỗi con trong rừng).
## Quái và NPC bật; người chơi luôn được tính đủ.
var can_rest := false
## Đang nghỉ thì cứ chừng này giây vẫn tính lại một lần, để biết nền còn đó không.
const REST_RECHECK := 0.25
var _rest_ticks := 0
var _rest_position := Vector3.INF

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
	if is_movement_locked():
		velocity.x = 0.0
		velocity.z = 0.0
	if not is_on_floor():
		if gravity_enabled:
			velocity.y -= gravity * delta
		if count == 0:
			coyote_time -= delta
	if _is_resting():
		return
	_slide()
	_rest_position = global_position
	if is_on_floor():
		count = 0
		coyote_time = 0.2

func _slide() -> void:
	move_and_slide()

## Vẫn đứng đúng chỗ của lần tính va chạm trước, trên mặt đất, không có vận tốc: kết quả sẽ y như cũ.
func _is_resting() -> bool:
	if not can_rest or not is_on_floor() or not velocity.is_zero_approx() or global_position != _rest_position:
		_rest_ticks = 0
		return false
	_rest_ticks += 1
	if _rest_ticks < maxi(1, roundi(REST_RECHECK * Engine.physics_ticks_per_second)):
		return true
	_rest_ticks = 0
	return false

## Hướng từ vector input (x: phải +, y: xuống +).
## eight = true: chia 8 ô 45°. false: trục mạnh hơn thắng (4 hướng như cũ).
static func direction_from_input(input: Vector2, eight: bool = true) -> String:
	if eight:
		var idx := wrapi(roundi(input.angle() / (PI / 4.0)), 0, 8)
		return DIRECTIONS_8[idx]
	if absf(input.x) > absf(input.y):
		return "right" if input.x > 0.0 else "left"
	return "down" if input.y > 0.0 else "up"

## Hướng từ from tới to trên mặt phẳng XZ (+X right, +Z down).
static func direction_to(from: Vector3, to: Vector3, eight: bool = true) -> String:
	var d := to - from
	return direction_from_input(Vector2(d.x, d.z), eight)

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
	if not DIRECTION_YAW.has(new_direction):
		return
	if not use_8_directions and DIAGONAL_FALLBACK.has(new_direction):
		new_direction = DIAGONAL_FALLBACK[new_direction][0]
	_next_direction = new_direction

## Tìm tên animation có thật trong AnimationPlayer.
## Thứ tự thử: base_hướng → base_hướng-gần (chéo → ngang → dọc) → base không hướng
## → ANIM_FALLBACK[base] rồi lặp lại. Không có gì thì trả "" (không play, không lỗi).
func resolve_animation(base: String, dir: String = direction) -> String:
	if anim_player == null or base == "":
		return ""
	var dirs: Array = [dir]
	dirs.append_array(DIAGONAL_FALLBACK.get(dir, []))
	var tried := {}
	var b := base
	while b != "" and not tried.has(b):
		tried[b] = true
		for d in dirs:
			var n: String = "%s_%s" % [b, d]
			if anim_player.has_animation(n):
				return n
		if anim_player.has_animation(b):
			return b
		b = ANIM_FALLBACK.get(b, "")
	if not _missing_warned.has(base):
		_missing_warned[base] = true
		push_warning("%s: không có animation '%s_%s'" % [name, base, dir])
	return ""

func get_animation_name() -> String:
	if current_animation == null:
		return ""
	return resolve_animation(current_animation)

func restart_animation() -> void:
	var anim_name := get_animation_name()
	if anim_player != null and anim_name != "":
		anim_player.stop()
		anim_player.play(anim_name)

func _check_changed_animation() -> void:
	var wanted = _next_animation
	if is_overlay_active():
		wanted = _overlay_anim
	elif _overlay_anim != "":
		clear_overlay_animation()           # hết giờ hoặc đã sang state khác (Dash, Hurt…)
	var force := _force_replay
	_force_replay = false
	var anim_changed: bool = wanted != current_animation
	var dir_changed: bool = direction != _played_direction
	if not anim_changed and not dir_changed and not force:
		return
	current_animation = wanted
	_played_direction = direction
	if anim_player == null or current_animation == null:
		return
	var anim_name := get_animation_name()
	if anim_name == "":
		return
	if force:
		anim_player.stop()
		anim_player.play(anim_name)
		return
	if anim_name == anim_player.current_animation:
		return
	var keep_pos := not anim_changed and anim_player.is_playing()
	var pos := anim_player.current_animation_position if keep_pos else 0.0
	anim_player.play(anim_name)
	if keep_pos and anim_player.current_animation_length > 0.0:
		anim_player.seek(fmod(pos, anim_player.current_animation_length), true)

## Ép chạy lại animation từ frame 0 ở frame sau (bắn liên tục cùng một animation).
func replay_animation() -> void:
	_force_replay = true

## Chạy animation "phủ" trong seconds giây mà không đổi state (vừa đi vừa đánh).
## Trong lúc này phím đi không xoay mặt (PlayerCharacter.face_input bỏ qua).
func play_overlay_animation(anim: String, seconds: float) -> void:
	if anim == "" or seconds <= 0.0:
		return
	_overlay_anim = anim
	_overlay_until = Time.get_ticks_msec() / 1000.0 + seconds
	_force_replay = true

func clear_overlay_animation() -> void:
	_overlay_anim = ""
	_overlay_until = 0.0

func is_overlay_active() -> bool:
	return _overlay_anim != "" and Time.get_ticks_msec() / 1000.0 < _overlay_until \
		and _can_show_overlay()

## Lớp con ghi đè: state nào cho phép animation phủ.
func _can_show_overlay() -> bool:
	return true

## Độ dài (giây) của animation base theo hướng hiện tại. Không có thì 0.
func get_animation_length(base: String) -> float:
	var n := resolve_animation(base)
	return anim_player.get_animation(n).length if n != "" else 0.0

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

func get_move_speed() -> float:
	if stats:
		return stats.get_value(Constants.Stat.MOVE_SPEED)   # đã gồm sprint và mọi buff/debuff
	# Trường hợp không có StatComponent thì xài tốc độ mặc định
	return FALLBACK_MOVE_SPEED * (sprint_multiplier if is_sprinting else 1.0)

func _on_changed_direction() -> void:
	pass

# =================== Ngủ khi ở xa người chơi (DistanceSleep) ===================

## Lúc này có được phép ngủ không. Lớp con trả false khi đang làm việc không được dừng giữa chừng.
func can_sleep() -> bool:
	return true

func is_asleep() -> bool:
	return _asleep

func set_asleep(on: bool) -> void:
	if on == _asleep:
		return
	_asleep = on
	_refresh_process_mode()

## Nơi DUY NHẤT đặt process_mode của nhân vật: gộp mọi lý do tắt xử lý, để hết lý do này không phá lý do kia.
func _refresh_process_mode() -> void:
	process_mode = Node.PROCESS_MODE_DISABLED if _asleep else Node.PROCESS_MODE_INHERIT
	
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
