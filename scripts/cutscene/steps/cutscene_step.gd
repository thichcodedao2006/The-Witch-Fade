class_name CutsceneStep
extends Node

## Một bước của Cutscene. Ghi đè run(); có await thì Cutscene chờ xong mới qua bước kế.

## Cutscene bật khi người chơi bỏ qua cảnh. Bước đang chạy dở vẫn chạy nốt ở nền,
## nên đừng làm gì ảnh hưởng gameplay sau khi skipped = true (vd. khoá lại điều khiển).
var skipped := false

func run() -> void:
	pass
