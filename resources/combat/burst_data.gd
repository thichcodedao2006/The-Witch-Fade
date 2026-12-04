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
## Quấn quanh + Bùng nổ: +10% sát thương.
@export var bonus_tags: Array[StringName] = [&"root"]
@export var bonus_mult := 1.1

@export_group("VFX")
@export var vfx_frames: SpriteFrames
@export var vfx_anim: StringName = &"explode"
@export var vfx_pixel_size := 0.03125
## Độ cao VFX so với chân mục tiêu (m).
@export var vfx_height := 0.4
@export var shake_strength := 0.06
