class_name BurstTier
extends Resource

## Một cỡ của hình Bùng nổ, chọn theo số stack Cháy bị kích (xem BurstData.tiers).

## Từ bao nhiêu stack thì dùng cỡ này.
@export var min_stacks := 1
@export var frames: SpriteFrames
@export var anim: StringName = &"explode"
@export var pixel_size := 0.03125
## Dịch hình lên (px) để điểm neo của anim trùng chân mục tiêu.
@export var offset := Vector2.ZERO
## Tỉ lệ vòng nổ và vết cháy dưới đất.
@export var ground_scale := 1.0
@export var ember_amount := 8
@export var ember_speed := 3.0
## Bán kính quầng sáng (m). 0 = tắt.
@export var glow_radius := 2.7
@export_group("Chữ")
@export var text_size := 36
## Độ cao chữ so với chân mục tiêu (m).
@export var text_height := 2.8
@export_group("Cảm giác")
@export var shake_strength := 0.08
@export var shake_duration := 0.2
## Dừng hình (giây thật). 0 = tắt.
@export var hitstop := 0.0
## Tên cue trong sound_library.tres.
@export var sound: StringName = &""
