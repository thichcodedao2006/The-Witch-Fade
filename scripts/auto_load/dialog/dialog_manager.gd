
extends Node

## Cầu nối giữa game và Dialogic:
## - start(): khóa điều khiển người chơi, ẩn gợi ý tương tác, chạy timeline.
## - Hết timeline: mở khóa.
## - Sự kiện Signal trong timeline được dịch thành hành động trong game.
##   Cú pháp: "flag:ten_co"  "unflag:ten_co"  (sau này thêm "quest:id", "item:id:so_luong"…)

signal dialogue_started(timeline: String)
signal dialogue_ended(timeline: String)

var current := ""

func _ready() -> void:
	Dialogic.timeline_ended.connect(_on_timeline_ended)
	Dialogic.signal_event.connect(_on_signal_event)

func is_running() -> bool:
	return current != ""

func start(timeline: String) -> void:
	if is_running() or timeline == "":
		return
	current = timeline
	_set_player_controls(false)
	EventBus.interact_prompt_hidden.emit()
	dialogue_started.emit(timeline)
	Dialogic.start(timeline)

func _on_timeline_ended() -> void:
	var finished := current
	current = ""
	_set_player_controls(true)
	dialogue_ended.emit(finished)

func _on_signal_event(argument: Variant) -> void:
	var parts := String(argument).split(":")
	match parts[0]:
		"flag":
			WorldState.set_flag(parts[1], true)
		"unflag":
			WorldState.set_flag(parts[1], false)
		_:
			push_warning("DialogueRunner: signal chưa hỗ trợ: %s" % argument)

func _set_player_controls(on: bool) -> void:
	var player := get_tree().get_first_node_in_group(Constants.Groups.PLAYER)
	if player and player.has_method("set_controls_enabled"):
		player.set_controls_enabled(on)
