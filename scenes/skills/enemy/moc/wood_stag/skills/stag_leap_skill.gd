class_name StagLeapSkill
extends StagFrenzyThornSkill

## GĐ3 · Bước Nhảy Hắc Tinh (chiêu đặc biệt, leap của artifact): leap_count lần liền: quay về người chơi,
## diễn "leap", sau leap_windup giây khóa chỗ người chơi đứng, vòng báo stomp_radius trong leap_time giây,
## boss bay vòng cung tới đó (cao leap_height_px px artifact ở giữa đường, sprite nhấc lên, thân vẫn trượt
## trên sàn nên tường vẫn chặn). Tiếp đất: rung, nổ trên đất (boom burst sc .8 + LAND sc 1,6), ai trong
## stomp_radius nhận power của tres + đẩy lùi, rồi root_count rễ gai trồi thành vòng cách root_ring m
## (báo root_tele giây, trúng bị Quấn, mỗi rễ root_power). Nghỉ leap_gap giây giữa 2 lần nhảy.
## Khi bay boss xuyên qua người chơi (tắt va chạm với người chơi), như artifact đáp thẳng lên chỗ đứng.

@export var leap_count := 2
@export var leap_windup := 0.38
@export var leap_time := 0.72
@export var leap_height_px := 150.0
@export var leap_gap := 0.32

var _leap_sprite_y := 0.0
var _leap_lifted := false
var _leap_ghost: PhysicsBody3D = null

func _init() -> void:
	super._init()
	stomp_radius = 2.0
	burst_scale = 2.0          # boom burst sc .8 (ART-BURST* vẽ ở .4)
	slam_scale = 6.4           # LAND_p3 sc 1,6 = slam × 1,2 (ART-SLAM* ~.3)
	shake_amount = 7.0
	root_count = 8
	root_ring = 2.5
	root_tele = 0.15
	root_scale = 1.1667        # rễ sc .7 (sheet ART-THORN vẽ ở cỡ sc .6)
	root_hit_radius = 0.594    # .42 × .7 + .3
	root_power = 4.0
	after_wait = 0.5

func _run(_dir: Vector3, _target: Vector3) -> void:
	for j in leap_count:
		_face(_target_pos())
		_anim("leap")
		if not await _wait(leap_windup):
			return
		var from := _ground(s.global_position)
		var to := _ground(_target_pos())
		_circle(to, _m(stomp_radius), leap_time)
		if not await _fly(from, to):
			return
		_land(_ground(s.global_position))
		if not await _wait(leap_gap):
			return
	await _wait(after_wait)

## Bay từ from tới to trong leap_time giây: mỗi frame đặt vận tốc để bám đúng điểm nội suy, nhấc sprite theo sin.
func _fly(from: Vector3, to: Vector3) -> bool:
	_lift_begin()
	var h := leap_height_px * 1.2 * s.vfx_pixel_size
	var t := 0.0
	while t < leap_time:
		await get_tree().physics_frame
		if not _ok():
			_lift_end()
			return false
		var dt := get_physics_process_delta_time()
		t += dt
		var k := minf(t / leap_time, 1.0)
		var want := from.lerp(to, k)
		var gap := want - s.global_position
		s.set_forced_move(Vector2(gap.x, gap.z) / maxf(dt, 0.001))
		if s.sprite:
			s.sprite.position.y = _leap_sprite_y + sin(PI * k) * h
	s.clear_forced_move()
	_lift_end()
	return _ok()

func _land(at: Vector3) -> void:
	_shake(shake_amount)
	_fx_ground_once("ART-BURSTG", at, burst_scale)
	_fx_once("ART-BURSTA", at, burst_scale)
	_fx_ground_once("ART-SLAMG", at, slam_scale)
	_fx_once("ART-SLAMA", at, slam_scale)
	_blast(at, _m(stomp_radius), data.get_power(_level), data.get_knockback(_level))
	for i in root_count:
		var a := TAU * i / root_count
		_thorn(at + Vector3(cos(a), 0.0, sin(a)) * _m(root_ring), root_tele, {"hit": false}, root_power)

func _lift_begin() -> void:
	if s.sprite and not _leap_lifted:
		_leap_sprite_y = s.sprite.position.y
		_leap_lifted = true
	var p := _target_node() as PhysicsBody3D
	if p:
		s.add_collision_exception_with(p)
		_leap_ghost = p

func _lift_end() -> void:
	if is_instance_valid(s):
		if s.sprite and _leap_lifted:
			s.sprite.position.y = _leap_sprite_y
		if is_instance_valid(_leap_ghost):
			s.remove_collision_exception_with(_leap_ghost)
	_leap_lifted = false
	_leap_ghost = null

func cancel() -> void:
	_lift_end()
	super.cancel()
