class_name BurstData
extends Resource

## Bùng nổ: kích toàn bộ stack Cháy trên mục tiêu, gây sát thương tức thì rồi xóa Cháy.
## Damage = stack × power_per_stack × mult (× bonus_mult nếu mục tiêu có bonus_tags),
## sau đó qua DamageCalculator (nhân Sát thương phép, Thủ của mục tiêu…).

@export var id: StringName = &"burst"
@export var display_name := "Bùng nổ"
## Tag của hiệu ứng Cháy (burn.tres có tags = [burn]).
@export var burn_tag: StringName = &"burn"
@export var power_per_stack := 25.0
## Ít hơn số stack này thì không nổ.
@export var min_stacks := 1
## Bán kính mặc định khi skill gọi detonate_area không truyền bán kính (tài liệu: 3 m).
@export var default_radius := 3.0

@export_group("Tương tác")
## Quấn quanh / Trói + Bùng nổ: +10% sát thương.
@export var bonus_tags: Array[StringName] = [&"root", &"entangle"]
@export var bonus_mult := 1.1
## Trạng thái bị vụ nổ tiêu mất (id). Rễ Trói (root_bind) không nằm ở đây nên vẫn giữ choáng.
@export var consumed_status: StringName = &"entangle"
## Tiêu được consumed_status thì sau khi nổ mục tiêu bén lửa lại chừng này stack Cháy.
@export var reburn_stacks := 10
@export var reburn_status: StatusData = preload("res://resources/combat/status/burn.tres")

@export_group("VFX")
## Các cỡ nổ, xếp theo min_stacks tăng dần. Nhiều stack hơn thì dùng cỡ lớn hơn.
@export var tiers: Array[BurstTier] = []
## Lửa co lại trước khi nổ (giây). Sát thương vẫn trừ ngay, chỉ hình đến sau.
@export var windup := 0.08
@export var windup_frames: SpriteFrames
@export var windup_anim: StringName = &"burn"
## Vòng nổ nằm trên đất.
@export var ground_frames: SpriteFrames
@export var ground_anim: StringName = &"blast_ground"
@export var scorch_texture: Texture2D
@export var scorch_time := 2.0
@export var ember_texture: Texture2D

## Cỡ lớn nhất mà số stack đạt tới (null nếu chưa khai báo cỡ nào).
func get_tier(stacks: int) -> BurstTier:
	var best: BurstTier = null
	for t in tiers:
		if t and stacks >= t.min_stacks:
			best = t
	return best
