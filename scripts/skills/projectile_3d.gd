class_name Projectile3D
extends HitArea3D

## Đạn bay thẳng trên mặt phẳng XZ, trúng HurtArea đầu tiên thì nổ VFX và tự hủy.
## Gán các biến trước khi add_child().

var velocity := Vector3.ZERO
var max_distance := 7.0
var frames: SpriteFrames
var fly_animation: StringName = &"fly"
var hit_animation: StringName = &"hit"
var sprite_pixel_size := 0.03
var hit_particle: Texture2D

var _travelled := 0.0
var _done := false
var _sprite: AnimatedSprite3D

func _ready() -> void:
	auto_hit_on_enter = true
	collision_layer = 0
	super._ready()
	hitted.connect(_on_hitted)
	if frames:
		_sprite = Vfx.make_sprite(frames, fly_animation, sprite_pixel_size, Vector2.ZERO, false)
		add_child(_sprite)
		_sprite.play(fly_animation)
		Vfx.orient_to_screen(_sprite, velocity.normalized())

func _physics_process(delta: float) -> void:
	if _done:
		return
	var step := velocity * delta
	global_position += step
	_travelled += step.length()
	if _travelled >= max_distance:
		_done = true
		queue_free()

func hit(hurt_area: Area3D) -> bool:
	if _done:
		return false
	var hurt := hurt_area as HurtArea3D
	if hurt and (hurt.health == null or hurt.health.is_dead):
		return false                         # bay xuyên xác
	return super.hit(hurt_area)

func _on_hitted(area: Area3D) -> void:
	_done = true
	var world := get_parent()
	var pos := area.global_position + Vector3.UP * 0.8
	if frames and frames.has_animation(hit_animation):
		Vfx.spawn_once(world, frames, hit_animation, pos, sprite_pixel_size)
	if hit_particle:
		Vfx.burst(world, hit_particle, pos, 6, 3.0, 0.4, 0.2)
	queue_free()
