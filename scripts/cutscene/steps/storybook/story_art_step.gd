class_name StoryArtStep
extends CutsceneStep

## Sổ chuyện: cho tranh minh hoạ đang mở diễn một hành động (animation trong AnimationPlayer "Anim" của tranh),
## ví dụ lính đi tuần, nhân vật cúi nhìn tay.
@export var animation := &""
## Tắt: bước sau chạy song song (thường dùng: tranh diễn trong lúc chữ đang hiện).
@export var wait := false

func run() -> void:
	var book := StoryBook.active
	var pg: StoryArtPage = book.art_page() if book else null
	if pg == null or pg.art == null:
		push_warning("%s: chưa có trang tranh" % name)
		return
	if wait:
		await pg.art.play(animation, true)
	else:
		pg.art.play(animation, false)
