class_name TutorialStep
extends Resource

## Một bước hướng dẫn: làm tối màn hình, chừa vùng sáng quanh phần HUD cần giới thiệu,
## con cú nói một đoạn thoại.

## Đường dẫn node trong HUD (tính từ node HUD), vd. "Root/PlayerFrame/Bars".
## Nhiều đường dẫn → vùng sáng bao trọn tất cả. Để trống → không có vùng sáng (chỉ màn tối + lời thoại).
@export var targets: Array[String] = []
## Chiếu cả node đang ẩn (dùng vị trí / kích thước của nó), vd. khung chi tiết nhiệm vụ
## bị ẩn khi sổ chưa có nhiệm vụ nào nhưng vẫn muốn chỉ cho người chơi chỗ đó.
@export var allow_hidden := false
## Nới vùng sáng ra ngoài (px, khung thiết kế 1920×1080).
@export var padding := 14.0
## Lời thoại. Ngoài BBCode của RichTextLabel còn có:
##   [key]Chuột trái[/key]  → phím bấm (chữ vàng đậm, nền ô phím)
##   [hl]Máu[/hl]          → thông tin quan trọng (chữ xanh ngọc đậm)
@export_multiline var text := ""
## Lời thoại khi chơi bằng cảm ứng (không có phím, chuột). Để trống = dùng text.
@export_multiline var touch_text := ""
## Chỉ chiếu khi chơi bằng cảm ứng (nút mà bản phím chuột không có, vd. cần di chuyển).
@export var touch_only := false
## Ảnh chân dung cho bước này (để trống = ảnh mặc định của TutorialSequence).
@export var portrait: Texture2D
