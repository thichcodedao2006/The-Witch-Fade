class_name StoryBookStep
extends CutsceneStep

## Sổ chuyện: hiện / mở bìa / gập / ẩn cuốn sách.
##   SHOW  – tạo sân khấu (bàn gỗ + sách đang gập). Cần chạy đầu tiên.
##   OPEN  – lật bìa mở sách (trang đầu đặt trước bằng StorySpreadStep với turn = false).
##   CLOSE – gập sách lại.
##   HIDE  – tắt dần nhạc, mờ sân khấu rồi xoá.
##   SKIP_MUTE – dùng trong skip_step_names của Cutscene: tắt tiếng + ẩn sách ngay (không xoá).
##               Đặt ở cuối cảnh; chạy bình thường thì sách đã bị HIDE xoá nên bước này không làm gì.
enum Mode { SHOW, OPEN, CLOSE, HIDE, SKIP_MUTE }

const BOOK_SCENE := "res://scenes/cutscenes/storybook/story_book.tscn"

@export var mode := Mode.SHOW
## SHOW: tạo sách ở trạng thái đã mở (khi chạy riêng một cảnh giữa truyện).
## Nếu sách đã có sẵn (cảnh trước chưa ẩn) thì bước SHOW bỏ qua.
@export var start_open := false
@export var duration := 2.2
## Tắt: bước sau chạy song song.
@export var wait := true

func run() -> void:
	match mode:
		Mode.SHOW:
			if StoryBook.active == null:
				var b := (load(BOOK_SCENE) as PackedScene).instantiate() as StoryBook
				get_tree().current_scene.add_child(b)
				if start_open:
					b.set_open()
		Mode.OPEN:
			await _call(func(): await StoryBook.active.open(duration))
		Mode.CLOSE:
			await _call(func(): await StoryBook.active.close(duration))
		Mode.HIDE:
			if StoryBook.active:
				await _call(func(): await StoryBook.active.hide_and_free(duration))
		Mode.SKIP_MUTE:
			if StoryBook.active:
				StoryBook.active.mute_and_hide()

func _call(f: Callable) -> void:
	if StoryBook.active == null:
		push_warning("%s: chưa có StoryBook (thiếu bước SHOW)" % name)
		return
	if wait:
		await f.call()
	else:
		f.call()
