class_name DialogStep
extends CutsceneStep

## Chạy một timeline Dialogic và chờ nó kết thúc.
@export var timeline := ""

@export_group("Tự chạy thoại")
## Bật: thoại tự sang câu sau, không cần bấm.
@export var auto_advance := false
## Chờ thêm sau khi chữ đã hiện hết (giây).
@export var fixed_delay := 1.2
## Chờ thêm theo độ dài câu (giây mỗi ký tự).
@export var per_character_delay := 0.035
## Tắt: người chơi bấm cũng không qua câu, giữ đúng nhịp cutscene.
@export var allow_skip := false

var _saved := {}
## Khoá input Dialogic "vô hạn" trong lúc thoại tự chạy; gỡ thủ công khi xong.
const INPUT_BLOCK_TIME := 36000.0

func run() -> void:
	if timeline == "":
		push_warning("%s: chưa đặt timeline" % name)
		return
	DialogManager.start(timeline)
	if auto_advance:
		_set_auto(true)          # đặt sau start(): Dialogic.start() reset input khi bắt đầu timeline
	while DialogManager.is_running():
		var finished: String = await DialogManager.dialog_ended
		if finished == timeline:
			break
	if auto_advance:
		_set_auto(false)
	if not skipped:
		CutsceneDirector.hold_controls()     # DialogManager vừa mở khóa, cảnh chưa xong

func _set_auto(on: bool) -> void:
	var inputs = Dialogic.Inputs
	var aa = inputs.auto_advance
	if on:
		_saved = {"fixed": aa.fixed_delay, "word": aa.per_word_delay, "char": aa.per_character_delay}
		aa.fixed_delay = fixed_delay
		aa.per_word_delay = 0.0
		aa.per_character_delay = per_character_delay
		aa.enabled_forced = true
		if not allow_skip:
			# Chặn mọi input của Dialogic (chuột, phím, chạm), kể cả bấm để hiện nhanh chữ.
			# Thoại vẫn tự chạy vì auto-advance không đi qua handle_input().
			inputs.block_input(INPUT_BLOCK_TIME)
	else:
		aa.enabled_forced = false
		inputs.input_block_timer.stop()          # gỡ khoá input
		if not _saved.is_empty():
			aa.fixed_delay = _saved.fixed
			aa.per_word_delay = _saved.word
			aa.per_character_delay = _saved.char
