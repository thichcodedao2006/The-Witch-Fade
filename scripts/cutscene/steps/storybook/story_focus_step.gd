class_name StoryFocusStep
extends CutsceneStep

## Sổ chuyện: máy quay trượt / phóng tới bìa, cả hai trang, trang trái hoặc trang phải.
@export var target := StoryBook.Focus.SPREAD
@export var duration := 1.5
## Nhân thêm độ phóng (1 = mặc định).
@export var zoom := 1.0
@export var wait := false

func run() -> void:
	var book := StoryBook.active
	if book == null:
		return
	if wait:
		await book.focus(target, duration, zoom)
	else:
		book.focus(target, duration, zoom)
