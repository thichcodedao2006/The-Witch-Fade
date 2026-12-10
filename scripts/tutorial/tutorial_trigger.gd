class_name TutorialTrigger
extends Node

## Đặt trong level: khi đủ điều kiện thì chiếu một TutorialSequence (một lần, nhớ bằng done_flag).
## Mặc định chờ tới lúc không có cutscene / thoại nào chạy và HUD đang hiện,
## giữ nguyên như vậy delay giây rồi mới chiếu — nên chuỗi hướng dẫn HUD đầu game
## chạy ngay sau cutscene mở đầu (kể cả khi bỏ qua cutscene).

@export var sequence: TutorialSequence
## Phải có đủ các cờ này (WorldState). Trống = không cần.
@export var require_flags: Array[String] = []
## Điều kiện phải giữ liên tục bao lâu (giây) trước khi chiếu.
@export var delay := 1.2
@export var enabled := true

var _ok_time := 0.0
var _running := false

func _process(delta: float) -> void:
	if not enabled or _running or sequence == null:
		return
	if sequence.done_flag != "" and WorldState.is_set(sequence.done_flag):
		set_process(false)
		return
	if not _ready_to_show():
		_ok_time = 0.0
		return
	_ok_time += delta
	if _ok_time >= delay:
		_play()

func _ready_to_show() -> bool:
	for f in require_flags:
		if not WorldState.is_set(f):
			return false
	if CutsceneDirector.is_playing() or CutsceneDirector.is_hud_hidden():
		return false
	if DialogManager.is_running() or get_tree().paused or TutorialOverlay.active != null:
		return false
	return get_tree().get_first_node_in_group(Constants.Groups.PLAYER) != null

func _play() -> void:
	_running = true
	var overlay := TutorialOverlay.new()
	overlay.sequence = sequence
	get_tree().current_scene.add_child(overlay)
	await overlay.finished
	_running = false
	set_process(false)
