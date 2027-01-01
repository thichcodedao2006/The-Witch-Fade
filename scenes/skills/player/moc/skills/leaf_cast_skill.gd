class_name LeafCastSkill
extends ProjectileSkill

## MOC-00 Lá Phi Đao — đòn nền hệ Mộc, combo 4 nhịp (số liệu trong LeafSkillData.steps):
##   FAN   quạt lá bay thẳng (dùng projectile_scenes, như ProjectileSkill)
##   ARC   2 lá bay vòng cung hai bên, chạm nhau ở điểm cố định trước mặt (arc_scene)
##   WHIRL lốc lá bay chậm về trước, gây Choáng lần trúng đầu (whirl_scene)
## Nhịp combo là trạng thái GIỮA các lần bấm nên được lưu ở biến thành viên (giống EmberSkill).

signal combo_step_changed(step: int, steps: int)

@export_group("Cảnh theo nhịp")
## Lá vòng cung (gốc scene: LeafArc).
@export var arc_scene: PackedScene
## Lốc lá (gốc scene: LeafWhirl).
@export var whirl_scene: PackedScene
## Lá xoáy ở tay lúc lá bay ra. Không dùng ô cast_effect vì ô đó hiện ngay lúc bấm.
@export var fire_effect: PackedScene
## Hiệu ứng hai lá vòng cung chạm nhau.
@export var clash_effect: PackedScene

var _step := -1
var _last_cast_time := -1000.0
var _current: LeafComboStep          # nhịp vừa bấm, Player / SkillCaster đọc ngay sau execute()

# ---------- Player / SkillCaster đọc ----------

## Tiếng nhân vật ra đòn đánh thường (chung mọi hệ), chỉ phát ở các nhịp đầu của combo.
const CAST_SOUND := &"player_basic_cast"
const CAST_SOUND_STEPS := 3
## Tiếng ra đòn nặng (nhịp 4 trở đi), phát đúng lúc đạn được tạo ra.
const HEAVY_SOUND := &"player_heavy_cast"

func roots_caster() -> bool:
	return _current != null and _current.roots_caster

func get_cast_anim() -> StringName:
	if _current and _current.anim != &"":
		return _current.anim
	return data.cast_anim

func get_cooldown_delay() -> float:
	# Hồi chiêu tính từ lúc lá bay ra, không phải lúc bấm.
	return _current.fire_delay / attack_speed() if _current else 0.0

func get_dash_cancel_delay() -> float:
	if _current == null or not _current.dash_cancel_after_fire:
		return -1.0
	return _current.fire_delay / attack_speed()      # lá bay ra rồi mới cho lướt

# ---------- Thi triển ----------

func _execute(level: int, dir: Vector3, target: Vector3) -> void:
	var d := data as LeafSkillData
	if d == null or d.steps.is_empty():
		push_warning("%s: cần LeafSkillData có steps" % skill_id)
		super._execute(level, dir, target)
		return

	var now := Time.get_ticks_msec() / 1000.0
	if now - _last_cast_time > d.combo_window or _step >= d.steps.size() - 1:
		_step = 0
	else:
		_step += 1
	_last_cast_time = now
	_current = d.steps[_step]
	combo_step_changed.emit(_step + 1, d.steps.size())
	if _step < CAST_SOUND_STEPS:
		AudioManager.play_at(CAST_SOUND, caster.global_position)   # tiếng nhân vật ra đòn (nhịp 1-3)

	if _current.fire_delay > 0.0:
		_fire_later(d, _current, level, dir)
	else:
		_fire(d, _current, level, dir)

func _fire_later(d: LeafSkillData, step: LeafComboStep, level: int, dir: Vector3) -> void:
	var delay := step.fire_delay / attack_speed()
	if step.roots_caster:
		caster.lock_movement(delay + 0.05)
	await get_tree().create_timer(delay, false).timeout
	if not is_instance_valid(caster) or (caster.health and caster.health.is_dead):
		return
	# Hurt / Dead rời state Cast sẽ gọi unlock_movement(): coi như bị ngắt.
	if step.roots_caster and not caster.is_movement_locked():
		_step = -1
		var sc := get_parent() as SkillCaster    # SkillInstance là con của SkillCaster
		if sc:
			sc.clear_cooldown(data.id)
		return
	_fire(d, step, level, dir)

func _fire(d: LeafSkillData, step: LeafComboStep, level: int, dir: Vector3) -> void:
	var flat := Vector3(dir.x, 0.0, dir.z).normalized()
	if flat == Vector3.ZERO:
		flat = Vector3.MODEL_FRONT
	var origin := get_cast_origin(flat)
	spawn_effect(fire_effect, origin)
	if d.steps.find(step) >= CAST_SOUND_STEPS:
		AudioManager.play_at(HEAVY_SOUND, origin)
	# Tiếng theo nhịp (không dùng cue "MOC-00" tự kêu lúc cast vì nhịp 4 khác tiếng và bắn trễ)
	AudioManager.play_at(&"moc_basic_whirl" if step.kind == LeafComboStep.Kind.WHIRL else &"moc_basic", origin)
	match step.kind:
		LeafComboStep.Kind.FAN:
			_fire_fan(d, step, level, flat, origin)
		LeafComboStep.Kind.ARC:
			_fire_arc(d, step, level, flat, origin)
		LeafComboStep.Kind.WHIRL:
			_fire_whirl(d, step, level, flat, origin)

# ---------- Từng kiểu nhịp ----------

func _fire_fan(d: LeafSkillData, step: LeafComboStep, level: int, dir: Vector3, origin: Vector3) -> void:
	var scene: PackedScene = SkillData.pick(projectile_scenes, level)
	if scene == null:
		push_warning("%s: thiếu scene lá" % skill_id)
		return
	var count := step.get_projectile_count(level)
	var statuses := _stacks(d.poison_status, step.poison_stacks)
	for i in count:
		var angle := deg_to_rad(step.spread_degrees * (i - (count - 1) * 0.5))
		var p: Projectile3D = scene.instantiate()
		_setup_projectile(p, step.get_power(level), statuses, level)
		p.direction = dir.rotated(Vector3.UP, angle)
		p.max_distance = d.get_range(level)
		add_to_world(p, origin)

func _fire_arc(d: LeafSkillData, step: LeafComboStep, level: int, dir: Vector3, origin: Vector3) -> void:
	if arc_scene == null:
		push_warning("%s: thiếu arc_scene" % skill_id)
		return
	var side := dir.cross(Vector3.UP)                 # vuông góc hướng bắn, trên mặt đất
	var end := origin + dir * step.arc_distance
	var mid := (origin + end) * 0.5
	var statuses := _stacks(d.poison_status, step.poison_stacks)
	var leader_done := false
	for s: float in [-1.0, 1.0]:
		var p := arc_scene.instantiate() as LeafArc
		if p == null:
			push_warning("%s: gốc arc_scene không phải LeafArc" % skill_id)
			return
		_setup_projectile(p, step.get_power(level), statuses, level)
		p.setup_arc(origin, mid + side * step.arc_bulge * s, end, step.arc_speed)
		if not leader_done:                           # chỉ một lá tạo vụ chạm
			leader_done = true
			p.setup_clash(clash_effect, step.clash_radius, step.get_clash_power(level),
				_stacks(d.poison_status, step.clash_poison_stacks), caster.target_hurt_mask)
		add_to_world(p, origin)

func _fire_whirl(d: LeafSkillData, step: LeafComboStep, level: int, dir: Vector3, origin: Vector3) -> void:
	if whirl_scene == null:
		push_warning("%s: thiếu whirl_scene" % skill_id)
		return
	var w := whirl_scene.instantiate() as LeafWhirl
	if w == null:
		push_warning("%s: gốc whirl_scene không phải LeafWhirl" % skill_id)
		return
	var ground := Vector3(origin.x, caster.global_position.y, origin.z)
	w.setup(caster, data, level, dir, step, _stacks(d.poison_status, step.poison_stacks), d.stun_status)
	add_to_world(w, ground + dir * step.whirl_offset)

# ---------- Nội bộ ----------

func _setup_projectile(p: Projectile3D, power: float, statuses: Array[StatusData], level: int) -> void:
	p.collision_mask |= caster.target_hurt_mask
	p.source = caster
	p.skill_id = data.id
	p.power = power
	p.element = data.element
	p.can_trigger_reaction = not data.is_basic()
	p.knockback_force = data.get_knockback(level)
	p.statuses_on_hit = statuses.duplicate()

static func _stacks(status: StatusData, count: int) -> Array[StatusData]:
	var out: Array[StatusData] = []
	if status:
		for i in count:
			out.append(status)
	return out
