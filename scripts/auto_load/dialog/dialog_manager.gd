# res://dialog/dialog_manager.gd  → Autoload "DialogManager" (không đặt class_name)
extends Node

## Cầu nối giữa game và Dialogic:
## - start(): khóa điều khiển người chơi, ẩn gợi ý tương tác, chạy timeline.
## - Hết timeline: mở khóa, phát dialog_ended.
## - Sự kiện Signal trong timeline được dịch thành hành động trong game.
##   Cú pháp: "flag:ten_co"  "unflag:ten_co"  (sau này thêm "quest:id", "item:id:so_luong"…)

signal dialog_started(timeline: String)
signal dialog_ended(timeline: String)

## Lớp vẽ của hộp thoại (trên HUD = 10).
@export var dialog_layer := 30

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
	dialog_started.emit(timeline)
	var layout: Node = Dialogic.start(timeline)
	_raise_layout(layout)

func _on_timeline_ended() -> void:
	var finished := current
	current = ""
	_set_player_controls(true)
	dialog_ended.emit(finished)

## Dịch signal trong timeline thành hành động của game. WorldState là nguồn sự thật.
func _on_signal_event(argument: Variant) -> void:
	var parts := String(argument).split(":")
	match parts[0]:
		"flag":
			WorldState.set_flag(parts[1], true)
		"unflag":
			WorldState.set_flag(parts[1], false)
		_:
			push_warning("DialogManager: signal chưa hỗ trợ: %s" % argument)

func _set_player_controls(on: bool) -> void:
	var player := get_tree().get_first_node_in_group(Constants.Groups.PLAYER)
	if player and player.has_method("set_controls_enabled"):
		player.set_controls_enabled(on)

## Đặt mọi CanvasLayer của giao diện hội thoại lên trên HUD.
func _raise_layout(layout: Node) -> void:
	if layout == null:
		return
	if layout is CanvasLayer:
		(layout as CanvasLayer).layer = dialog_layer
	for c in layout.find_children("*", "CanvasLayer", true, false):
		(c as CanvasLayer).layer = dialog_layer
