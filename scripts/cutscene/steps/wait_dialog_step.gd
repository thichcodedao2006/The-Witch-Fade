class_name WaitDialogStep
extends CutsceneStep

## Chờ hội thoại đang mở đóng lại. Dùng khi cutscene được bật bởi signal
## nằm giữa timeline (cảnh bắt đầu lúc hộp thoại vẫn còn trên màn hình).
func run() -> void:
	while DialogManager.is_running():
		await DialogManager.dialog_ended
	CutsceneDirector.hold_controls()     # DialogManager vừa mở khóa, cảnh chưa xong
