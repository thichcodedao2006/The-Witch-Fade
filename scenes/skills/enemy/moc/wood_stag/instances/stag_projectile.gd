class_name StagProjectile
extends Projectile3D

## Đạn của Mộc Hươu (lá, hạt, cánh hoa, gai gỗ). Thân va chạm bay ở tầm ngực người chơi;
## hình phát ra từ điểm phát trên đầu boss rồi hạ dần về thân: cao thêm lift × e^(−lift_decay·t)
## (giống artifact: z = 30 + (z0 − 30)·e^(−4,5t), va chạm vẫn tính trên mặt sàn).

@export var lift_decay := 4.5
@export var sprite: AnimatedSprite3D

var lift := 0.0
var _age := 0.0
## Pool (PoolManager): mỗi lần lấy ra từ kho tăng 1. Chỗ nào giữ viên đạn qua nhiều frame (lá boomerang,
## cầu lõi đuổi theo) lưu pool_gen lúc bắn và kiểm tra is_live(p, gen) — viên đã về kho hoặc đã bị chiêu
## khác lấy lại sẽ trả false. Thay queue_free() bằng despawn().
var pool_gen := 0

static func is_live(p, gen: int) -> bool:
	if p == null or not is_instance_valid(p) or not (p is StagProjectile):
		return false
	var sp := p as StagProjectile
	return sp.pool_gen == gen and not sp._done and sp.is_inside_tree()

## Bắt đầu bay sau khi skill gán xong direction / speed / max_distance (lần dùng lại cũng đặt lại từ đầu).
func launch() -> void:
	_done = false
	_travelled = 0.0
	_age = 0.0
	_velocity = direction.normalized() * speed
	_orient_visual()

## Thay cho queue_free(): trả viên đạn về kho.
func despawn() -> void:
	_done = true
	PoolManager.release(self)

func _on_pool_acquire() -> void:
	pool_gen += 1
	_done = true                     # chờ launch()
	add_to_group(GROUP)
	CutsceneDirector.join_world_hold(self)

func _on_pool_release() -> void:
	_done = true
	remove_from_group(GROUP)         # vùng chặn đạn (sương…) không thấy viên đã về kho
	remove_from_group(Constants.Groups.WORLD_HOLD)
	if has_meta(&"_hold_prev_mode"):  # bị giữ (cutscene) lúc về kho: trả process_mode gốc
		process_mode = get_meta(&"_hold_prev_mode")
		remove_meta(&"_hold_prev_mode")
	if sprite:
		sprite.stop()
		sprite.sprite_frames = null   # nằm chờ trong kho thì không giữ ảnh VFX trong VRAM (setup_visual gán lại)

func _on_reach_max_distance() -> void:
	despawn()

func _finish(effect_pos: Vector3) -> void:
	_done = true
	if hit_effect:
		var fx: Node3D = hit_effect.instantiate()
		Vfx.draw_on_top(fx)
		get_parent().add_child(fx)
		fx.global_position = effect_pos
	despawn()

## Gán hình MH-<base> theo giai đoạn trước khi add vào thế giới.
func setup_visual(base: String, phase: int, px: float) -> void:
	if sprite == null:
		return
	var c := StagFx.code(base, phase)
	sprite.sprite_frames = StagFx.frames(c)
	sprite.offset = StagFx.offset(c)
	sprite.pixel_size = px
	sprite.play(&"play")

func _physics_process(delta: float) -> void:
	_age += delta
	super._physics_process(delta)

func _orient_visual() -> void:
	super._orient_visual()
	if visual and lift > 0.0:
		visual.global_position += Vector3.UP * lift * exp(-lift_decay * _age)
