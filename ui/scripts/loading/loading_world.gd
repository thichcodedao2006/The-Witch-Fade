## Thế giới chuyển động phía sau màn hình Loading:
## mây vẽ sẵn trong tranh trôi qua lại như ảnh GIF, mây xa trôi ngang rồi quay vòng (cả hai đều sau núi/lâu đài), cối xay gió quay, ngọn lửa trên tay phù thủy bập bùng, chim bay ngang trời,
## camera trôi/zoom rất chậm. Đèn cửa sổ, sương, đom đóm do shader và CPUParticles2D trong scene tự chạy.
##
## Node này là Control kích thước cố định 1920×1080 (đúng tranh nền). Script tự phóng to phủ kín
## Control cha (kiểu "cover"), nên mọi toạ độ con (cối xay, ngọn lửa...) luôn khớp với tranh.
extends Control
class_name TWFLoadingWorld

const WORLD_SIZE := Vector2(1920, 1080)

@export_group("Nodes")
## Mây xa (con của FarClouds): trôi sang phải rồi quay vòng.
@export var drift_clouds: Array[Control] = []
## Mây tách từ tranh (con của SkyClouds): đung đưa qua lại quanh vị trí gốc.
@export var sway_clouds: Array[Control] = []
@export var windmill: Node2D
@export var flame: Sprite2D
@export var flame_glow: CanvasItem
## Các Sprite2D chim (hframes = 4).
@export var birds: Array[Sprite2D] = []

@export_group("Mây")
## Tốc độ mây xa đầu tiên (px thiết kế/giây). Mây sau nhân thêm cloud_speed_falloff^i.
@export var cloud_speed := 14.0
@export_range(0.3, 1.0) var cloud_speed_falloff := 0.78
## Biên độ đung đưa ngang trung bình của mây trong tranh (px thiết kế, 4 px = 1 pixel gốc).
@export var sway_amplitude := 36.0
## Chu kỳ đung đưa trung bình (giây). Mỗi đám mây lệch nhịp ngẫu nhiên quanh giá trị này.
@export var sway_period := 14.0
## Nhấp nhô dọc (px thiết kế).
@export var sway_bob := 4.0
## Làm tròn vị trí mây theo bước này (4 = nhảy từng pixel gốc như ảnh GIF pixel art, 0 = mượt).
@export var cloud_pixel_snap := 4.0

@export_group("Cối xay gió")
## Độ/giây.
@export var windmill_speed := 28.0

@export_group("Ngọn lửa")
@export var flame_fps := 10.0
@export var glow_min := 0.28
@export var glow_max := 0.45

@export_group("Chim")
@export var bird_speed := Vector2(60, 110)
@export var bird_flap_fps := 8.0
## Khoảng nghỉ (giây) trước khi một con chim bay lại.
@export var bird_delay := Vector2(2.0, 7.0)
## Dải độ cao bay (toạ độ thiết kế).
@export var bird_height := Vector2(120, 330)

@export_group("Camera trôi")
## Phóng to thêm tối đa (0.04 = 4%).
@export_range(0.0, 0.2) var zoom_amount := 0.035
## Chu kỳ zoom/pan (giây).
@export var drift_period := 24.0
## Biên độ lắc ngang (px thiết kế).
@export var pan_amount := 18.0

var _t := 0.0
var _cover_scale := 1.0
var _flame_t := 0.0
var _bird_state: Array[Dictionary] = []
var _rng := RandomNumberGenerator.new()
## Mỗi phần tử: {"origin": Vector2, "amp": float, "period": float, "phase": float}
var _sway_state: Array[Dictionary] = []

func _ready() -> void:
	_rng.randomize()
	size = WORLD_SIZE
	pivot_offset = WORLD_SIZE * 0.5
	var parent_ctrl := get_parent() as Control
	assert(parent_ctrl != null, "TWFLoadingWorld phải là con của một Control")
	parent_ctrl.resized.connect(_fit_cover)
	_fit_cover()
	var srng := RandomNumberGenerator.new()
	srng.seed = 1167
	for c in sway_clouds:
		assert(c != null, "TWFLoadingWorld: phần tử sway_clouds chưa gán")
		# Mây to trôi chậm và biên độ nhỏ hơn mây nhỏ, cho cảm giác xa gần.
		var big := clampf(c.size.x / 400.0, 0.0, 1.0)
		_sway_state.append({
			"origin": c.position,
			"amp": sway_amplitude * srng.randf_range(0.7, 1.3) * lerpf(1.15, 0.7, big),
			"period": sway_period * srng.randf_range(0.8, 1.35) * lerpf(0.9, 1.3, big),
			"phase": srng.randf() * TAU,
		})
	for b in birds:
		assert(b != null, "TWFLoadingWorld: phần tử birds chưa gán")
		var st := {"wait": _rng.randf_range(0.0, bird_delay.y), "speed": 0.0, "frame_t": 0.0}
		b.visible = false
		_bird_state.append(st)

func _fit_cover() -> void:
	var host := get_parent() as Control
	var s: float = maxf(host.size.x / WORLD_SIZE.x, host.size.y / WORLD_SIZE.y)
	_cover_scale = s
	position = (host.size - WORLD_SIZE) * 0.5
	scale = Vector2(s, s)

func _process(delta: float) -> void:
	_t += delta
	_update_drift()
	_update_clouds(delta)
	if windmill:
		windmill.rotation_degrees += windmill_speed * delta
	_update_flame(delta)
	_update_birds(delta)

func _update_drift() -> void:
	var p := (1.0 - cos(_t / drift_period * TAU)) * 0.5
	var z := _cover_scale * (1.0 + zoom_amount * p)
	scale = Vector2(z, z)
	var host := get_parent() as Control
	position = (host.size - WORLD_SIZE) * 0.5 + Vector2(sin(_t / drift_period * TAU * 0.5) * pan_amount, 0.0)

func _update_clouds(delta: float) -> void:
	var spd := cloud_speed
	for c in drift_clouds:
		c.set_meta("fx", c.get_meta("fx", c.position.x) + spd * delta)
		var x: float = c.get_meta("fx")
		if x > WORLD_SIZE.x + 40.0:
			x = -c.size.x - 40.0
			c.set_meta("fx", x)
		c.position.x = _snap(x)
		spd *= cloud_speed_falloff
	for i in sway_clouds.size():
		var c := sway_clouds[i]
		var st: Dictionary = _sway_state[i]
		var a: float = _t / st.period * TAU + st.phase
		var origin: Vector2 = st.origin
		c.position = Vector2(_snap(origin.x + sin(a) * st.amp), _snap(origin.y + sin(a * 0.5 + 1.0) * sway_bob))

func _snap(v: float) -> float:
	return snappedf(v, cloud_pixel_snap) if cloud_pixel_snap > 0.0 else v

func _update_flame(delta: float) -> void:
	if flame == null:
		return
	_flame_t += delta * flame_fps
	flame.frame = int(_flame_t) % maxi(flame.hframes, 1)
	if flame_glow:
		var flicker := 0.5 + 0.5 * sin(_t * 9.0) * sin(_t * 3.7 + 1.3)
		flame_glow.modulate.a = lerpf(glow_min, glow_max, flicker)

func _update_birds(delta: float) -> void:
	for i in birds.size():
		var b := birds[i]
		var st: Dictionary = _bird_state[i]
		if not b.visible:
			st.wait -= delta
			if st.wait <= 0.0:
				st.speed = _rng.randf_range(bird_speed.x, bird_speed.y)
				b.position = Vector2(-40.0, _rng.randf_range(bird_height.x, bird_height.y))
				b.visible = true
			continue
		b.position.x += st.speed * delta
		b.position.y += sin(_t * 1.3 + i) * 6.0 * delta
		st.frame_t += delta * bird_flap_fps
		b.frame = int(st.frame_t) % maxi(b.hframes, 1)
		if b.position.x > WORLD_SIZE.x + 40.0:
			b.visible = false
			st.wait = _rng.randf_range(bird_delay.x, bird_delay.y)
