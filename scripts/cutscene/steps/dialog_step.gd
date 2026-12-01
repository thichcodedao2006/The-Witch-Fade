class_name DialogStep
extends CutsceneStep

## Chạy một timeline Dialogic và chờ nó kết thúc.
@export var timeline := ""

func run() -> void:
	if timeline == "":
		push_warning("%s: chưa đặt timeline" % name)
		return
	DialogManager.start(timeline)
	while DialogManager.is_running():
		var finished: String = await DialogManager.dialog_ended
		if finished == timeline:
			break
	CutsceneDirector.hold_controls()     # DialogManager vừa mở khóa, cảnh chưa xong
