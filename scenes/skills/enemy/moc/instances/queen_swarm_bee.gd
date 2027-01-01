class_name QueenSwarmBee
extends SkillEntity

## Ong xung trận (Chiêu 4 GĐ2): không phải quái đầy đủ, chỉ bay + đốt 1 lần.
## Có HealthComponent + HurtArea3D: người chơi đánh được, hết máu thì rơi chết.
## - chase: đuổi người chơi (lái mượt + nhiễu), sống `life` giây.
## - charge_dir != 0: chờ `wait` giây rồi lao thẳng theo hướng đó (đàn xung trận).
## Chạm người chơi: anim sting 0,36 s → death 0,6 s (rơi, mờ dần). Hết giờ: chỉ death.
## Khung hình đọc thẳng từ bee_spritesheet, đánh số theo thứ tự khung (8 hướng), không phụ thuộc sheet xếp mấy cột.

const DIRS := [&"down", &"down_right", &"right", &"up_right", &"up", &"up_left", &"left", &"down_left"]
## [số frame, fps, lặp, frame đầu của hướng 0, bước theo hướng]
const ANIMS := {
	&"idle": [4, 12.0, true, 0, 4],
	&"move": [6, 14.0, true, 32, 8],
	&"sting": [6, 16.0, false, 288, 8],
	&"death": [6, 10.0, false, 384, 8],
}

@export var sprite: Sprite3D
@export var hit_area: HitArea3D
@export var hurt_area: HurtArea3D
@export var health: HealthComponent
@export var speed := 4.5
@export var steer := 3.0
@export var jitter := 2.5
@export var life := 7.0

## Đàn xung trận: hướng lao cố định (khác 0 thì không đuổi) và thời gian chờ xếp hàng.
var charge_dir := Vector3.ZERO
var hold_time := 0.0

var _vel := Vector3.ZERO
var _age := 0.0
var _anim := &"move"
var _anim_t := 0.0
var _dir_idx := 0
var _dying := false

func _ready() -> void:
	assert(sprite != null and hit_area != null, "QueenSwarmBee: chưa gán sprite / hit_area")
	setup_hit_area(hit_area, data.get_power(level), [], false)
	CutsceneDirector.join_world_hold(self)
	if health:
		health.died.connect(_die.bind(false))
	if hurt_area:
		hurt_area.hit_received.connect(_on_hit)
	if charge_dir != Vector3.ZERO:
		_vel = charge_dir.normalized() * speed
		_set_anim(&"idle")
		sprite.modulate.a = 0.55
	_face_vel(_vel if _vel != Vector3.ZERO else aim_dir)

func _physics_process(delta: float) -> void:
	_anim_t += delta
	_update_frame()
	if _dying:
		return
	if hold_time > 0.0:
		hold_time -= delta
		if hold_time <= 0.0:
			_set_anim(&"move")
			sprite.modulate.a = 1.0
		return
	_age += delta
	if _age >= life or not is_instance_valid(caster):
		_die(false)
		return

	if charge_dir == Vector3.ZERO:
		var tgt := _target()
		if tgt:
			var to := tgt.global_position - global_position
			to.y = 0.0
			var want := to.normalized() * speed + Vector3(randf_range(-1, 1), 0, randf_range(-1, 1)) * jitter
			_vel = _vel.lerp(want, minf(1.0, steer * delta))
	global_position += _vel * delta
	_face_vel(_vel)

	if hit_area.hit_once() > 0:
		_die(true)

func _target() -> Node3D:
	var e := caster as EnemyCharacter
	return e.target if e and e.has_valid_target() else null

func _die(stung: bool) -> void:
	if _dying:
		return
	_dying = true
	hit_area.set_deferred("monitoring", false)
	if hurt_area:
		hurt_area.set_deferred("monitorable", false)
	if stung:
		_set_anim(&"sting")
		await get_tree().create_timer(0.36, false).timeout
		if not is_inside_tree():
			return
	_set_anim(&"death")
	var tw := create_tween()
	tw.tween_property(sprite, "position:y", sprite.position.y - 0.6, 0.6)
	tw.parallel().tween_property(sprite, "modulate:a", 0.0, 0.24).set_delay(0.36)
	tw.tween_callback(queue_free)

func _on_hit(_result: DamageResult, dealt: float) -> void:
	if dealt <= 0.0 or _dying:
		return
	sprite.modulate = Color(3.0, 3.0, 3.0, sprite.modulate.a)
	var tw := create_tween().set_parallel()
	for c in ["r", "g", "b"]:
		tw.tween_property(sprite, "modulate:" + c, 1.0, 0.12)

func _set_anim(a: StringName) -> void:
	_anim = a
	_anim_t = 0.0

func _update_frame() -> void:
	var m: Array = ANIMS[_anim]
	var n := int(_anim_t * m[1])
	n = n % m[0] if m[2] else mini(n, m[0] - 1)
	sprite.frame = m[3] + _dir_idx * m[4] + n

## Chọn 1 trong 8 hướng sprite theo hướng bay trên màn hình.
func _face_vel(v: Vector3) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null or v.length() < 0.01:
		return
	var right := cam.global_basis.x
	var down := -_flat(-cam.global_basis.z)
	var a := fposmod(rad_to_deg(atan2(v.dot(right), v.dot(down))), 360.0)
	_dir_idx = int(round(a / 45.0)) % 8

static func _flat(v: Vector3) -> Vector3:
	v.y = 0.0
	return v.normalized()
