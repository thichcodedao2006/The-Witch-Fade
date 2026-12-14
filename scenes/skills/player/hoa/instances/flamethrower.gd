class_name Flamethrower
extends SkillEntity

## Luồng lửa HOA-01, bám theo người dùng. FlamethrowerSkill gán số liệu trước add_child
## và gọi set_aim() mỗi frame. Hết nhịp hoặc bị ngắt: stop() → phát finished,
## chạy anim tắt rồi tự xóa.

signal finished

@export var visual: Node3D
@export var flame: AnimatedSprite3D
## Hiệu ứng nhỏ trên mục tiêu mỗi nhịp trúng (tùy chọn, scene OneShotEffect).
@export var hit_effect: PackedScene

@export_group("Vị trí")
## Đẩy hình về phía camera (m) để không bị mặt đất che. Nhỏ thì pixel đều hơn.
@export var toward_camera := 0.25

@export_group("Animation")
@export var start_anim: StringName = &"start"
@export var loop_anim: StringName = &"loop"
@export var end_anim: StringName = &"end"

var tick_count := 10
var tick_interval := 0.5
var power := 16.0
var reach := 4.0
var half_angle := deg_to_rad(45.0)
var burn_list: Array[StatusData] = []
var cast_point: StringName = &"CastPoint"   # FlamethrowerSkill gán từ data.cast_point
var _hand := Vector3(0.0, 0.8, 0.0)          # tay so với chân người dùng, tính lại mỗi frame theo aim_dir
## Tốc độ xoay tối đa (rad/s). 0 = không xoay. FlamethrowerSkill gán.
var turn_speed := 0.0
var _want_dir := Vector3.ZERO                # hướng con trỏ muốn, aim_dir xoay dần tới

var _elapsed := 0.0
var _ticks_done := 0
var _stopping := false

func _ready() -> void:
	_hand = caster.get_cast_origin(cast_point, aim_dir) - caster.global_position
	if flame:
		flame.animation_finished.connect(_on_flame_finished)
		_play(start_anim if _has(start_anim) else loop_anim)
	_update_pose()

## Hướng con trỏ muốn phun tới. aim_dir sẽ xoay dần theo turn_speed.
func set_aim(dir: Vector3) -> void:
	var flat := Vector3(dir.x, 0.0, dir.z)
	if flat.length() > 0.01:
		_want_dir = flat.normalized()

func _physics_process(delta: float) -> void:
	if not is_instance_valid(caster):
		queue_free()
		return
	if not _stopping:
		_turn(delta)
	_update_pose()
	if _stopping:
		return
	_elapsed += delta
	# Nhịp đầu gây đòn ngay frame đầu, các nhịp sau cách nhau tick_interval.
	while _ticks_done < tick_count and _elapsed >= _ticks_done * tick_interval:
		_deal_tick()
		_ticks_done += 1
	if _elapsed >= tick_count * tick_interval:
		stop()

## Xoay aim_dir về _want_dir, tối đa turn_speed rad/s.
func _turn(delta: float) -> void:
	if turn_speed <= 0.0 or _want_dir == Vector3.ZERO:
		return
	var ang := aim_dir.signed_angle_to(_want_dir, Vector3.UP)
	var max_step := turn_speed * delta
	var step := clampf(ang, -max_step, max_step)
	if absf(step) > 0.0001:
		aim_dir = aim_dir.rotated(Vector3.UP, step).normalized()

func stop() -> void:
	if _stopping:
		return
	_stopping = true
	finished.emit()
	BurnBurst.detonate_area(self, caster.global_position, reach, caster, caster.target_hurt_mask, &"burst_test")   # TEST – xóa sau
	if _has(end_anim):
		_play(end_anim)
	else:
		queue_free()

# ---------- Gây đòn ----------

func _deal_tick() -> void:
	var center := caster.global_position
	var blast := AreaBlast.new()          # chỉ mượn find_targets (cầu bán kính reach)
	blast.source = caster
	blast.radius = reach
	blast.mask = caster.target_hurt_mask
	for hurt in blast.find_targets(self, center + Vector3.UP * _hand.y):
		if not _in_cone(center, hurt.global_position):
			continue
		hurt.receive_hit(_make_packet(hurt))
		if hit_effect:
			var fx := hit_effect.instantiate() as Node3D
			Vfx.draw_on_top(fx)
			get_parent().add_child(fx)
			fx.global_position = hurt.global_position + Vector3.UP * 0.5

func _in_cone(center: Vector3, pos: Vector3) -> bool:
	var to := pos - center
	to.y = 0.0
	if to.length() < 0.6:                  # sát người: luôn trúng
		return true
	return aim_dir.angle_to(to.normalized()) <= half_angle

func _make_packet(hurt: HurtArea3D) -> DamagePacket:
	var p := DamagePacket.new()
	p.source = caster
	p.skill_id = data.id
	p.element = data.element
	p.power = power
	p.can_trigger_reaction = _ticks_done == 0     # chỉ nhịp đầu được kích phản ứng
	p.apply_statuses = burn_list.duplicate()
	p.hit_position = hurt.global_position
	return p

# ---------- Hình ảnh ----------

func _update_pose() -> void:
	# Hướng phun xoay được nên tính lại tay mỗi frame (theo aim_dir, mượt chứ không nhảy 8 hướng).
	_hand = caster.get_cast_origin(cast_point, aim_dir) - caster.global_position
	var origin := caster.global_position + _hand
	global_position = origin
	if visual:
		Orient.face_along_ground(visual, origin, aim_dir, toward_camera)	

func _on_flame_finished() -> void:
	if flame.animation == start_anim and not _stopping:
		_play(loop_anim)
	elif flame.animation == end_anim:
		queue_free()

func _has(anim: StringName) -> bool:
	return flame != null and flame.sprite_frames != null \
		and flame.sprite_frames.has_animation(anim)

func _play(anim: StringName) -> void:
	if _has(anim):
		flame.play(anim)
