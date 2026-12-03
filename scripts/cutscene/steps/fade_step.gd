class_name FadeStep
extends CutsceneStep

## Làm tối / sáng màn hình bằng lớp đen của GameManager (layer 100, trên HUD và hộp thoại).
## Mở màn: một FadeStep alpha = 1 + instant (đen ngay), rồi một FadeStep alpha = 0 để tan dần.

## 1 = đen hoàn toàn, 0 = trong suốt.
@export_range(0.0, 1.0, 0.05) var alpha := 0.0
@export var duration := 1.5
## Đặt ngay, không tween (dùng cho khung hình đầu tiên).
@export var instant := false
## Tắt: bước sau chạy song song với fade (vd. thoại hiện lên khi màn hình còn đang sáng dần).
@export var wait := true

func run() -> void:
	if instant:
		GameManager.set_fade_alpha(alpha)
		return
	if wait:
		await GameManager.fade_to(alpha, duration)
	else:
		GameManager.fade_to(alpha, duration)
