class_name FishingReel
extends RefCounted

## Logic thuần của minigame kéo cá (Circular Gauge + Mash). Không biết Node/UI.
## Góc tính bằng độ: 0 = vị trí 6 giờ (đáy), tăng theo chiều kim đồng hồ.
## Mỗi lần nhấp cộng một xung vận tốc; ngừng nhấp thì kim rơi về 0 có gia tốc như trọng lực.

enum Event {
	NONE,
	PHASE_CLEARED,
	CAUGHT,
	TIMED_OUT,
}

# --- Thông số (FishingSpot gán từ @export trước khi start) ---
var needle_max: float = 350.0
var tap_impulse: float = 150.0
var gravity: float = 620.0
var max_speed: float = 420.0
var progress_gain: float = 0.25
var progress_drain: float = 0.15
var zone_min: float = 60.0
var zone_max: float = 300.0
var min_zone_shift: float = 70.0
var transition_time: float = 0.4

# --- Trạng thái đọc từ ngoài ---
var needle: float = 0.0
var velocity: float = 0.0
var zone_center: float = 180.0
var zone_width: float = 70.0
var progress: float = 0.0
var phase: int = 0
var phase_count: int = 1
var time_left: float = 0.0
## Khóa đồng hồ hết giờ trong lượt hướng dẫn đầu tiên để người chơi không bị tuột cá khi đọc.
var freeze_timer: bool = false

var _fall_scale: float = 1.0
var _transition: float = 0.0


func start(fish: FishEntry) -> void:
	assert(fish != null, "FishingReel.start: fish null")
	needle = 0.0
	velocity = 0.0
	progress = 0.0
	phase = 0
	phase_count = fish.get_phase_count()
	zone_width = fish.get_zone_degrees()
	time_left = fish.get_reel_time_limit()
	_fall_scale = fish.get_needle_fall_scale()
	_transition = 0.0
	_pick_zone(-1.0)


## Đang nhích kim xuống mà nhấp → đảo chiều ngay lập tức rồi mới cộng xung.
func tap() -> void:
	if velocity < 0.0:
		velocity = 0.0
	velocity = minf(velocity + tap_impulse, max_speed)


func is_in_zone() -> bool:
	return absf(needle - zone_center) <= zone_width * 0.5


func is_transitioning() -> bool:
	return _transition > 0.0


func tick(delta: float) -> Event:
	_step_needle(delta)

	# Khựng ngắn khi đổi phase: kim vẫn chạy, tiến trình & đồng hồ tạm dừng.
	if _transition > 0.0:
		_transition -= delta
		return Event.NONE

	if is_in_zone():
		progress += progress_gain * delta
	else:
		progress = maxf(0.0, progress - progress_drain * delta)

	if progress >= 1.0:
		progress = 1.0
		if phase + 1 >= phase_count:
			return Event.CAUGHT
		phase += 1
		progress = 0.0
		_transition = transition_time
		_pick_zone(zone_center)
		return Event.PHASE_CLEARED

	if not freeze_timer:
		time_left -= delta
		if time_left <= 0.0:
			time_left = 0.0
			return Event.TIMED_OUT
	return Event.NONE


func _step_needle(delta: float) -> void:
	velocity = clampf(velocity - gravity * _fall_scale * delta, -max_speed, max_speed)
	needle += velocity * delta
	if needle <= 0.0:
		needle = 0.0
		velocity = maxf(velocity, 0.0)
	elif needle >= needle_max:
		needle = needle_max
		velocity = minf(velocity, 0.0)


## Chọn vị trí Target Zone nằm trọn trong [zone_min, zone_max], cách zone cũ đủ xa.
func _pick_zone(previous_center: float) -> void:
	var half := zone_width * 0.5
	var lo := zone_min + half
	var hi := maxf(lo, zone_max - half)
	var center := randf_range(lo, hi)
	for _i in 8:
		if previous_center < 0.0 or absf(center - previous_center) >= min_zone_shift:
			break
		center = randf_range(lo, hi)
	zone_center = center
