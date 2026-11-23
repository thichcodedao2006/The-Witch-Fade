class_name MeleeHit
extends SkillEntity

## Vùng đánh cận chiến tức thời: gây đòn MỘT lần lên mọi mục tiêu đang ở trong vùng rồi biến mất.
##
##   MeleeHit (Node3D)
##   ├── HitArea3D            (script hit_area_3d.gd)
##   │   └── CollisionShape3D (SphereShape3D, đặt trong Editor; bán kính chỉnh theo area_size)
##   └── (tùy chọn) hiệu ứng hình ảnh

## Hiệu ứng áp lên mục tiêu khi trúng (độc, chậm…). Trống: chỉ gây sát thương.
@export var statuses_on_hit: Array[StatusData] = []

@onready var _area: HitArea3D = $HitArea3D

func _ready() -> void:
	face_aim(self)
	setup_hit_area(_area, data.get_power(level), statuses_on_hit)
	fit_hit_area(_area)
	await wait_physics()                 # Area3D cần vài frame vật lý mới thấy vùng chồng lấn
	if not still_valid():
		return
	_area.hit_once()
	queue_free()
