class_name StoryTextStep
extends CutsceneStep

## Sổ chuyện: viết một đoạn lên trang chữ hiện tại.
## Lời dẫn và lời thoại đều là một đoạn, ví dụ: Chàng hỏi: “Ngươi muốn gì ở ta?”
## Người chơi bấm (Enter / chuột trái) để hiện hết ngay; ở chế độ INPUT thì bấm tiếp để sang bước sau.

enum Advance { AUTO, INPUT }

@export_multiline var text := ""
## Chữ cái đầu to trong ô đỏ (đoạn mở đầu chương).
@export var drop_cap := false
## Ký tự mỗi giây. 0 = tự chọn: 35 cho lời dẫn, 24.5 cho đoạn có lời thoại (“…”) để kịp lồng tiếng.
@export var chars_per_second := 0.0
## Lồng tiếng cho đoạn này (nếu có): chờ tiếng đọc xong mới sang bước sau.
@export var voice: AudioStream
@export var advance := Advance.AUTO
## Nghỉ sau khi chữ hiện hết (giây, chế độ AUTO). Âm = tự tính theo độ dài để kịp đọc.
@export var hold := -1.0
## Tiếng bút lông sột soạt khi chữ đang hiện.
@export var quill_sound := true
## Tên con rối trong tranh đang mở sẽ mấp máy miệng khi đoạn này hiện (để trống nếu là lời dẫn).
@export var talker := &""

func run() -> void:
	var book := StoryBook.active
	var page: StoryTextPage = book.text_page() if book else null
	if page == null:
		push_warning("%s: chưa có trang chữ" % name)
		return
	page.show_flourish()
	var para := page.add_paragraph(text, drop_cap)
	var cps := chars_per_second if chars_per_second > 0.0 else (24.5 if text.contains("“") else 35.0)
	var dur := text.length() / cps
	var vp: AudioStreamPlayer = null
	if voice:
		vp = book.play_sfx(voice)
	if quill_sound:
		book.set_quill(true)
	var puppet: StoryPuppet = null
	var ap := book.art_page()
	if talker != &"" and ap and ap.art:
		puppet = ap.art.get_node_or_null(NodePath(talker)) as StoryPuppet
		if puppet:
			puppet.talking = true
	var skipped := [false]
	var on_skip := func():
		skipped[0] = true
		para.finish()
	book.advance_pressed.connect(on_skip)
	await para.reveal(dur)
	book.advance_pressed.disconnect(on_skip)
	book.set_quill(false)
	if puppet and is_instance_valid(puppet):
		puppet.talking = false
	if vp and is_instance_valid(vp) and vp.playing and not skipped[0]:
		await vp.finished
	if advance == Advance.INPUT:
		await book.advance_pressed
	else:
		await get_tree().create_timer(hold if hold >= 0.0 else 0.4 + text.length() * 0.009).timeout
