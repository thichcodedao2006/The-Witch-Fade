class_name Ember
extends Projectile3D

## Cầu lửa của Tàn Lửa. Phát cường hóa (nhịp 3) gọi empower() trước khi vào thế giới.

@export_group("Cường hóa")
@export var collision_shape: CollisionShape3D
## Hiệu ứng nổ to hơn cho phát cường hóa. Để trống: dùng hit_effect thường.
@export var empowered_hit_effect: PackedScene

func empower(scale_mult: float) -> void:
	# Phải gọi TRƯỚC add_child: Projectile3D._ready() lưu visual.scale làm tỉ lệ gốc
	# và Orient.face_screen() giữ tỉ lệ đó mỗi khung hình.
	if visual:
		visual.scale *= scale_mult
	if collision_shape and collision_shape.shape is SphereShape3D:
		var s := collision_shape.shape.duplicate() as SphereShape3D   # không sửa shape dùng chung
		s.radius *= scale_mult
		collision_shape.shape = s
	if empowered_hit_effect:
		hit_effect = empowered_hit_effect
