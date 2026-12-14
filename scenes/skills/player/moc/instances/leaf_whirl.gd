class_name LeafWhirl
extends Node3D

## Lốc lá (nhịp 4 của MOC-00). Bay thẳng trên mặt đất theo hướng ngắm trong whirl_duration giây.
## Mỗi whirl_tick giây gây đòn lên mọi địch trong bán kính (lần đầu trúng mỗi địch: thêm Choáng),
## liên tục cuốn địch về tâm. Hết giờ: chạy anim tan rồi tự xóa.
## LeafCastSkill gọi setup() TRƯỚC khi thêm vào thế giới.

@export var sprite: AnimatedSprite3D
@export var start_anim: StringName = &"start"
@export var loop_anim: StringName = &"loop"
@export var end_anim: StringName = &"end"
## Độ cao tâm vùng quét (m). Vùng quét là hình cầu, đặt khoảng giữa thân quái.
@export var sweep_height := 0.8
## Hiệu ứng mỗi lần trúng (tùy chọn, để trống cho đỡ rối).
@export var hit_effect: PackedScene
@export var hit_effect_height := 0.8
@export_flags_3d_physics var wall_mask := 1

var _caster: BaseCharacter
var _data: SkillData
var _level := 1
var _dir := Vector3.MODEL_FRONT
var _step: LeafComboStep
var _statuses: Array[StatusData] = []
var _stun: StatusData
var _radius := 1.2
var _time_left := 1.0
var _tick_left := 0.0                # 0: trúng ngay khi vừa mọc
var _stunned: Dictionary = {}        # instance id HurtArea đã bị Choáng bởi lốc này
var _ending := false

func setup(p_caster: BaseCharacter, p_data: SkillData, p_level: int, p_dir: Vector3,
		p_step: LeafComboStep, statuses: Array[StatusData], stun: StatusData) -> void:
	_caster = p_caster
	_data = p_data
	_level = p_level
	_dir = Vector3(p_dir.x, 0.0, p_dir.z).normalized()
	_step = p_step
	_statuses = statuses
	_stun = stun
	_radius = p_step.get_whirl_radius(p_level)
	_time_left = p_step.whirl_duration

func _ready() -> void:
	CutsceneDirector.join_world_hold(self)
	if sprite:
		sprite.animation_finished.connect(_on_anim_finished)
		sprite.play(start_anim)

func _physics_process(delta: float) -> void:
	if _ending or _step == null:
		return
	if not is_instance_valid(_caster):
		_finish()
		return
	var move := _dir * _step.whirl_speed * delta
	if not _blocked(move):
		global_position += move
	var targets := _targets()
	_pull(targets, delta)
	_tick_left -= delta
	if _tick_left <= 0.0:
		_tick_left += _step.whirl_tick
		for hurt in targets:
			_hit(hurt)
	_time_left -= delta
	if _time_left <= 0.0:
		_finish()

func _targets() -> Array[HurtArea3D]:
	var b := AreaBlast.new()
	b.source = _caster
	b.radius = _radius
	b.mask = _caster.target_hurt_mask
	return b.find_targets(self, global_position + Vector3.UP * sweep_height)

func _hit(hurt: HurtArea3D) -> void:
	var p := DamagePacket.new()
	p.source = _caster
	p.skill_id = _data.id
	p.element = _data.element
	p.power = _step.get_power(_level)
	p.can_trigger_reaction = not _data.is_basic()
	p.apply_statuses = _statuses.duplicate()
	var id := hurt.get_instance_id()
	if _stun and not _stunned.has(id):
		_stunned[id] = true
		p.apply_statuses.append(_stun)
	p.hit_position = hurt.global_position
	hurt.receive_hit(p)
	if hit_effect:
		var fx: Node3D = hit_effect.instantiate()
		Vfx.draw_on_top(fx)
		get_parent().add_child(fx)
		fx.global_position = hurt.global_position + Vector3.UP * hit_effect_height

## Cuốn địch về tâm. move_and_collide nên không kéo xuyên tường; quái miễn khựng (boss…) không bị cuốn.
func _pull(targets: Array[HurtArea3D], delta: float) -> void:
	if _step.whirl_pull <= 0.0:
		return
	for hurt in targets:
		var body := hurt.owner as CharacterBody3D
		if body == null or body == _caster:
			continue
		if body.has_method(&"is_stagger_immune") and body.call(&"is_stagger_immune"):
			continue
		var to := global_position - body.global_position
		to.y = 0.0
		var dist := to.length()
		if dist < 0.2:
			continue
		body.move_and_collide(to / dist * minf(_step.whirl_pull * delta, dist))

## Tia ngang ở độ cao vùng quét: gặp tường thì lốc đứng lại xoay tại chỗ.
func _blocked(move: Vector3) -> bool:
	var from := global_position + Vector3.UP * sweep_height
	var q := PhysicsRayQueryParameters3D.create(from, from + move.normalized() * (move.length() + _radius * 0.5), wall_mask)
	return not get_world_3d().direct_space_state.intersect_ray(q).is_empty()

func _finish() -> void:
	if _ending:
		return
	_ending = true
	if sprite and sprite.sprite_frames and sprite.sprite_frames.has_animation(end_anim):
		sprite.play(end_anim)
	else:
		queue_free()

func _on_anim_finished() -> void:
	if sprite.animation == start_anim and not _ending:
		sprite.play(loop_anim)
	elif sprite.animation == end_anim:
		queue_free()
