class_name StagProjectile
extends Projectile3D

## Đạn của Mộc Hươu (lá, hạt, cánh hoa, gai gỗ). Thân va chạm bay ở tầm ngực người chơi;
## hình phát ra từ điểm phát trên đầu boss rồi hạ dần về thân: cao thêm lift × e^(−lift_decay·t)
## (giống artifact: z = 30 + (z0 − 30)·e^(−4,5t), va chạm vẫn tính trên mặt sàn).

@export var lift_decay := 4.5
@export var sprite: AnimatedSprite3D

var lift := 0.0
var _age := 0.0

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
