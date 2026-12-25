class_name RoutineStep
extends Node

## Một việc trong lịch sinh hoạt: đi tới một chỗ rồi chạy animation ở đó một lúc.
## Bưng đồ: đặt walk_anim = "carry_box" / "carry_bucket" ở bước đi giao.
## Kiểu việc mới thì viết lớp con, ghi đè _choose_spot() hoặc _act().

## Còn cách đích chừng này thì đi thẳng tới, không né nữa: đích thường nằm sát giếng, thùng, ghế.
const FINAL_APPROACH := 1.4
const ARRIVE_DISTANCE := 0.12
## Tắc đường lâu hơn chừng này (giây) thì bỏ bước.
const STUCK_TIME := 1.5

@export var spot: RoutineSpot
## Animation lúc đi. Trống = đi bộ bình thường.
@export var walk_anim := ""
## Animation khi đã tới nơi. Trống = đứng yên.
@export var act_anim := ""
## Cả hai = 0: chỉ là điểm đi ngang qua (vd. vòng qua góc nhà), không dừng lại.
@export var act_time_min := 4.0
@export var act_time_max := 7.0
## Khả năng làm bước này mỗi vòng (1 = luôn làm).
@export_range(0.0, 1.0) var chance := 1.0
## Đi quá lâu chưa tới thì bỏ bước (giây).
@export var max_walk_time := 40.0

var _spot: RoutineSpot = null
var _acting := false
var _entered := false        # đã tới sát đích, đang đi thẳng vào chỗ
var _time := 0.0
var _stuck := 0.0
var _last_distance := INF

## false: lúc này không làm được, chuyển sang bước sau.
func begin(n: NPCCharacter) -> bool:
	if randf() > chance:
		return false
	_spot = _choose_spot(n)
	if _spot == null:
		return false
	_spot.reserve(n)
	_acting = false
	_entered = false
	_time = max_walk_time
	_stuck = 0.0
	_last_distance = INF
	n.play(_walk_anim_of(n))
	return true

## Gọi mỗi khung vật lý. true = xong bước (hoặc đành bỏ vì không tới được).
func update(n: NPCCharacter, delta: float) -> bool:
	_time -= delta
	if _time <= 0.0:
		return true
	if _acting:
		n.stop_moving()
		_act(n, delta)
		return false
	if _walk(n, delta):
		if act_time_max <= 0.0:
			return true
		_acting = true
		_time = randf_range(act_time_min, act_time_max)
		n.stop_moving()
		n.face_direction(_spot.face_dir(), true)
		_spot.mark_arrived()
		_start_act(n)
	return _stuck > STUCK_TIME

## Luôn được gọi khi rời bước, kể cả bị ngắt giữa chừng.
func finish(n: NPCCharacter) -> void:
	n.stop_moving()
	if _spot:
		_spot.release(n)
	_spot = null
	_acting = false

# =================== Lớp con ghi đè ===================

## true: NPC phải thức dù ở xa người chơi (vd. đang đi sang làng khác).
func keeps_awake() -> bool:
	return false

func _choose_spot(n: NPCCharacter) -> RoutineSpot:
	return spot if spot and spot.is_free_for(n) else null

## Đi (có né vật cản) tới điểm này trước, còn cách _entry_reach() thì đi thẳng vào chỗ.
func _entry_point() -> Vector3:
	return _spot.global_position

func _entry_reach() -> float:
	return FINAL_APPROACH

## Điểm đang nhắm tới lúc còn xa. Lớp con ghi đè để vòng qua vật cản trước khi tới _entry_point().
func _approach_point(_n: NPCCharacter) -> Vector3:
	return _entry_point()

func _start_act(n: NPCCharacter) -> void:
	n.play(act_anim if act_anim != "" else n.anim_idle)

func _act(n: NPCCharacter, _delta: float) -> void:
	if not n.anim_player.is_playing():
		n.replay_animation()                     # animation một lần (vd. pick_up): làm lại tới hết giờ

# =================== Đi ===================

func _walk_anim_of(n: NPCCharacter) -> String:
	return walk_anim if walk_anim != "" else n.anim_walk

func _walk(n: NPCCharacter, delta: float) -> bool:
	var to := _spot.global_position - n.global_position
	to.y = 0.0
	var distance := to.length()
	if distance <= ARRIVE_DISTANCE:
		return true
	var speed := n.data.walk_speed if n.data else 1.5
	if not _entered:
		_entered = distance < 0.5 or n.flat_distance(_entry_point()) <= _entry_reach()
	if not _entered:
		n.move_to_point(_approach_point(n), speed)
		_stuck = _stuck + delta if n.is_path_blocked() else 0.0
		return false
	var dir := to / distance
	speed = minf(speed, distance / delta)        # không đi lố rồi giật lùi
	n.velocity.x = dir.x * speed
	n.velocity.z = dir.z * speed
	n.face_direction(dir)
	# Bị vật cản chặn ngay sát đích: đứng đó mà làm luôn cũng được.
	_stuck = _stuck + delta if distance > _last_distance - 0.1 * delta else 0.0
	_last_distance = distance
	if _stuck > 0.4 and distance < 0.6:
		_stuck = 0.0
		return true
	return false
