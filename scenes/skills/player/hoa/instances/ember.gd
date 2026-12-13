class_name Ember
extends Projectile3D

## Cầu lửa của Tàn Lửa. EmberSkill gọi setup_blast() / empower() TRƯỚC khi vào thế giới.
## Có bán kính nổ: trúng thì nổ diện rộng (mục tiêu chính 100%, quanh đó secondary_ratio).
## explode_at_end: bay hết tầm hoặc chạm tường cũng nổ.

@export_group("Cường hóa")
@export var collision_shape: CollisionShape3D
## Hiệu ứng nổ to hơn cho đạn to. Để trống: dùng hit_effect thường.
@export var empowered_hit_effect: PackedScene

@export_group("Hình đạn")
@export var head_sprite: AnimatedSprite3D
@export var trail_sprite: AnimatedSprite3D
@export var big_head_anim := &"fly_l"
@export var big_trail_anim := &"trail_l"
## Bản vẽ to lớn hơn bản thường bao nhiêu lần (HOA-00: 1.5).
@export var big_art_scale := 1.5
@export var big_trail_x := -1.14
## Trail nằm dọc mặt đất thay vì dựng theo màn hình:
## bắn lên/xuống thì trail co theo phối cảnh, không cắm xuống đất.
@export var trail_along_ground := true

@export_group("Âm thanh")
## Cue tiếng nổ (SoundLibrary). Phát cùng lúc hiệu ứng nổ.
@export var explode_sound: StringName = &"hoa_basic_explode"

## EmberSkill gán theo nhịp combo trước khi vào thế giới.
var sound_pitch := 1.0
var sound_volume_db := 0.0


var _blast_mask := 0
var _blast_radius := 0.0
var _secondary_ratio := 0.6
var _explode_at_end := false
var _exploded := false
var _trail_x := 0.0   # vị trí x của trail (đã tính đổi cỡ khi empower)


func setup_blast(mask: int, radius: float, secondary_ratio: float, at_end: bool) -> void:
	_blast_mask = mask
	_blast_radius = radius
	_secondary_ratio = secondary_ratio
	_explode_at_end = at_end

func empower(scale_mult: float) -> void:
	# Phải gọi TRƯỚC add_child: Projectile3D._ready() lưu visual.scale làm tỉ lệ gốc.
	var use_big_art := head_sprite != null and head_sprite.sprite_frames != null \
			and head_sprite.sprite_frames.has_animation(big_head_anim)
	if use_big_art:
		# Đổi cả autoplay vì AnimatedSprite3D sẽ chạy autoplay trong _ready().
		head_sprite.animation = big_head_anim
		head_sprite.autoplay = String(big_head_anim)
		if trail_sprite:
			trail_sprite.animation = big_trail_anim
			trail_sprite.autoplay = String(big_trail_anim)
			trail_sprite.position.x = big_trail_x
	if visual:
		# Có bản vẽ to thì chỉ phóng phần chênh còn lại (1.5 / 1.5 = 1, không vỡ pixel).
		visual.scale *= (scale_mult / big_art_scale) if use_big_art else scale_mult
	if collision_shape and collision_shape.shape is SphereShape3D:
		var s := collision_shape.shape.duplicate() as SphereShape3D
		s.radius *= scale_mult
		collision_shape.shape = s
	if empowered_hit_effect:
		hit_effect = empowered_hit_effect

func hit(hurt_area: Area3D) -> bool:
	if _blast_radius <= 0.0:
		return super.hit(hurt_area)
	if _done:
		return false
	var hurt := hurt_area as HurtArea3D
	if hurt == null or hurt.owner == get_source() or hurt.health == null or hurt.health.is_dead:
		return false
	_explode(hurt.global_position, hurt)
	hitted.emit(hurt_area)                # → _on_hitted → _finish
	return true

func _on_reach_max_distance() -> void:
	if _explode_at_end and _blast_radius > 0.0:
		_finish(global_position)
	else:
		super._on_reach_max_distance()

func _finish(effect_pos: Vector3) -> void:
	if _done:
		return
	if _explode_at_end and not _exploded and _blast_radius > 0.0:
		_explode(global_position, null)   # hết tầm / chạm tường
	if hit_effect:                         # có hiệu ứng nổ thì có tiếng nổ
		var p := AudioManager.play_at(explode_sound, effect_pos)
		if p:
			p.pitch_scale *= sound_pitch
			p.volume_db += sound_volume_db
	super._finish(effect_pos)

func _explode(center: Vector3, primary: HurtArea3D) -> void:
	_exploded = true
	var b := AreaBlast.new()
	b.source = get_source()
	b.skill_id = skill_id
	b.element = element
	b.power = power
	b.radius = _blast_radius
	b.secondary_ratio = _secondary_ratio
	b.mask = _blast_mask
	b.statuses = statuses_on_hit
	b.tags = tags
	b.knockback = knockback_force
	b.can_trigger_reaction = can_trigger_reaction
	b.detonate(self, center, primary)

func _ready() -> void:
	# Lưu trước super._ready() vì Projectile3D._ready() gọi _orient_visual() ngay.
	if trail_sprite:
		_trail_x = trail_sprite.position.x
	super._ready()

func _orient_visual() -> void:
	super._orient_visual()
	if not (trail_along_ground and trail_sprite and visual):
		return
	var flat := Vector3(_velocity.x, 0.0, _velocity.z)
	if flat.length() < 0.001:
		return
	# Tâm trail lùi về sau đạn theo hướng bay trên mặt đất, rồi nằm dọc theo hướng đó.
	var center := global_position + flat.normalized() * _trail_x * _visual_scale.x
	Orient.face_along_ground(trail_sprite, center, flat, toward_camera, keep_upright, _visual_scale)
