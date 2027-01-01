class_name EmberSkill
extends ProjectileSkill

## HOA-00 Tàn Lửa: đòn nền hệ Hỏa, combo 4 nhịp (số liệu trong EmberSkillData.steps).
## Nhịp nào roots_caster = false thì vừa đi vừa bắn; true thì đứng im (state Cast).
## Đánh ngay sau khi lướt: Xung Lửa.
## Nhịp combo là trạng thái GIỮA các lần bắn nên được lưu ở biến thành viên.

signal combo_step_changed(step: int, steps: int)

## Hiệu ứng của Xung Lửa (tùy chọn).
@export var dash_strike_effect: PackedScene

var _step := -1
var _last_cast_time := -1000.0
var _current: EmberComboStep          # nhịp vừa bắn, Player đọc ngay sau khi bắn
var _dash_strike := false

# ---------- Player đọc ----------

## Tiếng nhân vật ra đòn đánh thường (chung mọi hệ), chỉ phát ở các nhịp đầu của combo.
const CAST_SOUND := &"player_basic_cast"
const CAST_SOUND_STEPS := 3
## Tiếng ra đòn nặng (nhịp 4 trở đi), phát đúng lúc đạn được tạo ra.
const HEAVY_SOUND := &"player_heavy_cast"

func roots_caster() -> bool:
	if _dash_strike or _current == null:
		return false
	return _current.roots_caster

func get_cast_anim() -> StringName:
	if not _dash_strike and _current and _current.anim != &"":
		return _current.anim
	return data.cast_anim

func get_cooldown_delay() -> float:
	# Nhịp có gồng: hồi chiêu bắt đầu tính sau khi gồng xong.
	if not _dash_strike and _current:
		return _current.windup / attack_speed()
	return 0.0

func get_dash_cancel_delay() -> float:
	if _dash_strike or _current == null or not _current.dash_cancel_after_fire:
		return -1.0
	return _current.windup / attack_speed()          # gồng xong là đạn đã bay

# ---------- Thi triển ----------

func _execute(level: int, dir: Vector3, target: Vector3) -> void:
	var d := data as EmberSkillData
	if d == null or d.steps.is_empty():
		push_warning("%s: cần EmberSkillData có steps" % skill_id)
		super._execute(level, dir, target)
		return

	var now := Time.get_ticks_msec() / 1000.0
	if d.dash_strike_enabled and _just_dashed(d):
		_dash_strike = true
		_current = null
		_step = 0                                     # Xung Lửa tính là nhịp 1
		_last_cast_time = now
		combo_step_changed.emit(1, d.steps.size())
		_do_dash_strike(d, level, dir)
		return

	_dash_strike = false
	if now - _last_cast_time > d.combo_window or _step >= d.steps.size() - 1:
		_step = 0
	else:
		_step += 1
	_last_cast_time = now
	_current = d.steps[_step]
	combo_step_changed.emit(_step + 1, d.steps.size())
	if _step < CAST_SOUND_STEPS:
		AudioManager.play_at(CAST_SOUND, caster.global_position)   # tiếng nhân vật ra đòn (nhịp 1-3)

	if _current.windup > 0.0:
		_fire_after_windup(d, _current, level, dir)
	else:
		_fire(d, _current, level, dir)

func _fire_after_windup(d: EmberSkillData, step: EmberComboStep, level: int, dir: Vector3) -> void:
	var windup := step.windup / attack_speed()
	caster.lock_movement(windup + 0.05)
	_grow_in_hand(step, dir)
	await get_tree().create_timer(windup, false).timeout
	# Hurt / Dead rời state Cast sẽ gọi unlock_movement(): coi như bị ngắt.
	if not is_instance_valid(caster) or not caster.is_movement_locked():
		_step = -1
		var sc := get_parent() as SkillCaster    # SkillInstance là con của SkillCaster
		if sc:
			sc.clear_cooldown(data.id)
		return
	_fire(d, step, level, dir)

## Quả cầu lớn dần từ người ra tới chỗ đạn sẽ bay ra, hết gồng thì biến mất (đạn thật thế chỗ).
func _grow_in_hand(step: EmberComboStep, dir: Vector3) -> void:
	var cam := get_viewport().get_camera_3d()
	if step.charge_scene == null or cam == null:
		return
	var to_cam := cam.global_basis.z.normalized() * 0.6       # như Projectile3D.toward_camera
	var end := get_cast_origin(dir) + to_cam
	var ball := spawn_effect(step.charge_scene, end - dir * 0.8)
	ball.global_basis = cam.global_basis.orthonormalized()
	ball.scale = Vector3.ONE * 0.15
	ball.reset_physics_interpolation()
	var tw := ball.create_tween().set_parallel()
	tw.tween_property(ball, "scale", Vector3.ONE, step.windup / attack_speed()).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_property(ball, "global_position", end, step.windup / attack_speed())
	tw.chain().tween_callback(ball.queue_free)

func _fire(d: EmberSkillData, step: EmberComboStep, level: int, dir: Vector3) -> void:
	var scene: PackedScene = step.projectile_scene
	if scene == null:
		scene = SkillData.pick(projectile_scenes, level)
	if scene == null:
		push_warning("%s: thiếu scene đạn" % skill_id)
		return
	var origin := get_cast_origin(dir)
	if d.steps.find(step) >= CAST_SOUND_STEPS:
		AudioManager.play_at(HEAVY_SOUND, origin)
	# Tiếng phát lúc đạn bay ra (không dùng cue "HOA-00" tự kêu lúc bấm vì đòn 4 có gồng)
	var snd := AudioManager.play_at(&"hoa_basic", origin)
	if snd:
		snd.pitch_scale *= step.sound_pitch
		snd.volume_db += step.sound_volume_db
	var count := maxi(step.projectile_count, 1)
	var statuses := _burn_list(d.burn_status, step.burn_stacks)
	for i in count:
		var angle := deg_to_rad(step.spread_degrees * (i - (count - 1) * 0.5))
		var p: Projectile3D = scene.instantiate()
		p.collision_mask |= caster.target_hurt_mask
		p.source = caster
		p.skill_id = data.id
		p.power = step.get_power(level)
		p.element = data.element
		p.can_trigger_reaction = false
		p.knockback_force = data.get_knockback(level)
		p.direction = dir.rotated(Vector3.UP, angle)
		p.max_distance = d.get_range(level)
		p.statuses_on_hit = statuses.duplicate()
		var ember := p as Ember
		if ember:
			ember.sound_pitch = step.sound_pitch
			ember.sound_volume_db = step.sound_volume_db
			ember.setup_blast(caster.target_hurt_mask, step.explode_radius,
				d.secondary_ratio, step.explode_at_end)
			if step.visual_scale > 1.0:
				ember.empower(step.visual_scale)
		add_to_world(p, origin)

func _do_dash_strike(d: EmberSkillData, level: int, dir: Vector3) -> void:
	if d.dash_strike_lunge > 0.0:
		caster.move_and_collide(Vector3(dir.x, 0.0, dir.z) * d.dash_strike_lunge)
	var center := caster.global_position + dir * d.dash_strike_offset + Vector3.UP * 0.8
	AudioManager.play_at(&"hoa_basic", center)
	spawn_effect(dash_strike_effect, center)
	var b := AreaBlast.new()
	b.source = caster
	b.skill_id = data.id
	b.element = data.element
	b.power = d.get_dash_strike_power(level)
	b.radius = d.dash_strike_radius
	b.secondary_ratio = d.secondary_ratio
	b.mask = caster.target_hurt_mask
	b.statuses = _burn_list(d.burn_status, d.dash_strike_burn)
	b.knockback = data.get_knockback(level)
	b.detonate(caster, center)

# ---------- Nội bộ ----------

func _just_dashed(d: EmberSkillData) -> bool:
	if not caster.has_method(&"seconds_since_dash"):
		return false
	return float(caster.call(&"seconds_since_dash")) <= d.dash_strike_window

static func _burn_list(status: StatusData, stacks: int) -> Array[StatusData]:
	var out: Array[StatusData] = []
	if status:
		for i in stacks:
			out.append(status)
	return out
