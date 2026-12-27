class_name GrillCooking
extends RefCounted

## Luật chín của trò nướng cá: thuần số, không biết gì về cảnh hay túi đồ.
## Thân cá chia thành SIDES mặt quanh trục gậy, mặt 0 là lưng. Mặt nào hướng vào lửa thì nóng lên,
## mỗi mặt nhớ độ chín riêng: dưới COOKED là sống, từ burn_at trở lên là cháy, khoảng giữa là vàng.

enum Result { RAW, GOLDEN, BURNT }

const SIDES := 24
const COOKED := 0.62
## Ngưỡng cháy khi khoảng vàng rộng 100%.
const BURNT_BASE := 1.15
## Lửa nằm chếch ra trước gậy, để người chơi nhìn thấy mặt đang chín.
const FIRE_ANGLE := deg_to_rad(35.0)
## Hơi nóng tỏa quanh con cá, mặt nào cũng nhận.
const AMBIENT := 0.05
## Độ chín đẹp nhất, dùng để đổi "chín trong bao nhiêu giây" thành tốc độ nóng.
const SWEET_SPOT := 0.88
## Phần cá còn sống tối đa mà vẫn nhấc được.
const RAW_TOLERANCE := 0.09
const FLARE_TIME := 1.1
const FLARE_POWER := 2.4
const FLARE_WARNING := 0.5
const MAX_SPIN := 9.0

var heat := PackedFloat32Array()
var angle := 0.3
var spin := 0.0
var time := 0.0
## Sức lửa: 1 = bình thường, lên tới FLARE_POWER khi bùng.
var flame := 1.0
## Lửa sắp bùng (nửa giây trước khi bùng).
var warning := false
var burn_at := BURNT_BASE

var _rates := PackedFloat32Array()
var _spin_speed := 0.0
var _burnt_share := 0.0
var _flares := false
var _until_flare := 0.0
var _flare_left := 0.0
var _rng := RandomNumberGenerator.new()


## Số cá được phép nướng khi nhiệm vụ đang cần `reserved` con.
static func free_count(have: int, reserved: int) -> int:
	return maxi(0, have - reserved)


## seconds: Cá Rô Suối xoay đều thì vàng đẹp ở giây thứ mấy. golden: độ rộng khoảng vàng (1 = 100%).
## spin_speed: rad/giây khi giữ phím. burnt_share: cháy từ bao nhiêu phần con cá thì hỏng.
func _init(fish: GrillFishData, seconds := 14.0, golden := 1.3, spin_speed := 3.14,
		burnt_share := 1.0 / 3.0, rng_seed := 0) -> void:
	if rng_seed != 0:
		_rng.seed = rng_seed
	heat.resize(SIDES)
	_rates.resize(SIDES)
	burn_at = COOKED + (BURNT_BASE - COOKED) * golden
	_spin_speed = spin_speed
	_burnt_share = burnt_share
	_flares = fish.flares
	_until_flare = _rng.randf_range(2.5, 5.0)
	var average := 0.0
	for i in 720:
		average += _exposure(i / 720.0 * TAU) / 720.0
	var base := SWEET_SPOT / (average * maxf(seconds, 0.1))
	for i in SIDES:
		_rates[i] = base * fish.speed * (1.0 - fish.back_thickness * cos(i * TAU / SIDES))


## input: -1..1 khi giữ phím. drag: góc kéo chuột trong khung hình này (rad), NAN = không kéo.
func step(delta: float, input: float, drag := NAN) -> void:
	time += delta
	_turn(delta, input, drag)
	_tend_fire(delta)
	for i in SIDES:
		heat[i] += delta * _rates[i] * flame * _exposure(i * TAU / SIDES + angle - PI + FIRE_ANGLE)
	# Hơi nóng lan sang hai mặt bên cạnh
	var old := heat.duplicate()
	for i in SIDES:
		heat[i] += delta * 0.35 * ((old[(i + 1) % SIDES] + old[(i + SIDES - 1) % SIDES]) * 0.5 - old[i])


## Phần con cá đang sống / vàng / cháy, cộng lại bằng 1.
func shares() -> Vector3:
	var raw := 0
	var burnt := 0
	for h in heat:
		if h < COOKED:
			raw += 1
		elif h >= burn_at:
			burnt += 1
	return Vector3(raw, SIDES - raw - burnt, burnt) / float(SIDES)


func result() -> Result:
	var s := shares()
	if s.z >= _burnt_share - 0.0001:
		return Result.BURNT
	return Result.RAW if s.x > RAW_TOLERANCE else Result.GOLDEN


## Độ chín của mặt nóng nhất, để biết lúc nào nên bốc khói.
func hottest() -> float:
	return heat[hottest_side()]


func hottest_side() -> int:
	var best := 0
	for i in SIDES:
		if heat[i] > heat[best]:
			best = i
	return best


## g: góc lệch so với hướng nhìn thẳng vào lửa.
static func _exposure(g: float) -> float:
	return pow(maxf(0.0, cos(g)), 1.3) + AMBIENT


func _turn(delta: float, input: float, drag: float) -> void:
	if is_nan(drag):
		spin += (input * _spin_speed - spin) * minf(1.0, delta * (9.0 if input != 0.0 else 5.0))
		angle += spin * delta
		return
	angle += drag
	spin = clampf(spin * 0.7 + drag / maxf(delta, 0.001) * 0.3, -MAX_SPIN, MAX_SPIN)


func _tend_fire(delta: float) -> void:
	if _flares:
		_until_flare -= delta
		warning = _until_flare > 0.0 and _until_flare < FLARE_WARNING
		if _until_flare <= 0.0:
			_flare_left = FLARE_TIME
			_until_flare = _rng.randf_range(3.2, 6.2)
		_flare_left -= delta
	flame += ((FLARE_POWER if _flare_left > 0.0 else 1.0) - flame) * minf(1.0, delta * 8.0)
