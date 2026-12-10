class_name TutorialSequence
extends Resource

## Một chuỗi hướng dẫn chạy liền nhau (TutorialOverlay chiếu), xong thì bật done_flag.

@export var id: StringName = &""
## Cờ WorldState bật khi xem xong / bỏ qua → không chiếu lại (lưu cùng save).
@export var done_flag := ""
## Tên hiện trên khung thoại.
@export var speaker_name := "???"
## Chân dung mặc định và các khung "đang nói" (chạy vòng trong lúc chữ đang hiện).
@export var portrait: Texture2D
@export var talk_frames: Array[Texture2D] = []
@export var steps: Array[TutorialStep] = []
