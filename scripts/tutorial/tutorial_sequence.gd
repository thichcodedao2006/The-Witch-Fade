class_name TutorialSequence
extends Resource

## Một chuỗi hướng dẫn chạy liền nhau (TutorialOverlay chiếu), xong thì bật done_flag.

@export var id: StringName = &""
## Cờ WorldState bật khi xem xong / bỏ qua → không chiếu lại (lưu cùng save).
@export var done_flag := ""
## Tên hiện trên khung thoại. Để trống = ẩn dòng tên (chỉ còn chân dung + lời giải thích).
@export var speaker_name := ""
## Chân dung mặc định và các khung "đang nói" (chạy vòng trong lúc chữ đang hiện).
@export var portrait: Texture2D
@export var talk_frames: Array[Texture2D] = []
@export var steps: Array[TutorialStep] = []
## Vị trí khung thoại con cú:
##   AUTO          — dưới khung sáng, không đủ chỗ thì trên, rồi hai bên (như cũ)
##   CENTER        — luôn giữa màn hình (hợp với HUD)
##   OPPOSITE_SIDE — sang nửa màn hình đối diện khung sáng (hợp với Sổ phù thủy)
enum PanelPlacement { AUTO, CENTER, OPPOSITE_SIDE }
@export var panel_placement: PanelPlacement = PanelPlacement.AUTO
