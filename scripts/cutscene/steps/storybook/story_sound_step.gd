class_name StorySoundStep
extends CutsceneStep

## Sổ chuyện: âm thanh. SFX phát một lần; MUSIC / AMBIENCE phát lặp và thay bản đang chạy; STOP_* tắt dần.
enum Kind { SFX, MUSIC, AMBIENCE, STOP_MUSIC, STOP_AMBIENCE }

@export var kind := Kind.SFX
@export var stream: AudioStream
@export_range(-40, 12) var volume_db := 0.0
## Thời gian to dần / nhỏ dần (MUSIC, AMBIENCE, STOP_*).
@export var fade := 1.5
## SFX: chờ phát xong.
@export var wait := false
## Phát trễ (giây) – bước sau vẫn chạy ngay, trừ khi wait.
@export var delay := 0.0

func run() -> void:
	var book := StoryBook.active
	if book == null:
		return
	if delay > 0.0:
		if wait:
			await get_tree().create_timer(delay).timeout
		else:
			get_tree().create_timer(delay).timeout.connect(_play.bind(book))
			return
	await _play(book)

func _play(book: StoryBook) -> void:
	if not is_instance_valid(book):
		return
	match kind:
		Kind.SFX:
			var p := book.play_sfx(stream, volume_db)
			if wait and p:
				await p.finished
		Kind.MUSIC:
			book.play_loop(book.music, stream, volume_db, fade)
		Kind.AMBIENCE:
			book.play_loop(book.ambience, stream, volume_db, fade)
		Kind.STOP_MUSIC:
			book.stop_loop(book.music, fade)
		Kind.STOP_AMBIENCE:
			book.stop_loop(book.ambience, fade)
