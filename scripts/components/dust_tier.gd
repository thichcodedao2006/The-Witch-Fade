## Một mức bụi bước chân, gắn với một animation.
class_name DustTier
extends Resource

## Tên animation gốc, không kèm hướng: walk, sprint, dash_roll…
@export var anim := "walk"
## Mốc chân chạm đất trong một vòng anim (0 → 1).
@export var phases := PackedFloat32Array([0.0, 0.5])
## Độ to đốm bụi (nhân scale).
@export var size := 1.0
## Tỉ lệ số hạt so với Amount của dust_puff (0 → 1).
@export_range(0.0, 1.0, 0.05) var amount := 0.5
## Tốc độ chạy hạt: lớn thì bung nhanh, tan nhanh.
@export var speed := 1.0
## Scene bụi riêng cho mức này (vd. vòng bụi tiếp đất). Để trống: dùng puff_scene của FootstepDust.
@export var scene: PackedScene

static func make(p_anim: String, p_phases: PackedFloat32Array, p_size: float,
		p_amount: float, p_speed := 1.0) -> DustTier:
	var t := DustTier.new()
	t.anim = p_anim
	t.phases = p_phases
	t.size = p_size
	t.amount = p_amount
	t.speed = p_speed
	return t
