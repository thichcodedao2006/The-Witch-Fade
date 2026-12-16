class_name PicturePanelBinder
extends Node

## Cầu nối Gameplay (EventBus.picture_view_requested / sliding_puzzle_requested) ↔ 2 panel tranh trong HUD.
## Mở panel: khóa điều khiển người chơi, đứng hình thế giới, ẩn HUD gameplay (giống ShopBinder).
## Panel xin đóng → trả lại mọi thứ rồi phát EventBus.picture_panel_closed.

@export var viewer_ui: TWFPictureViewerUI
@export var puzzle_ui: TWFSlidingPuzzleUI
@export var hud: TWFHud

var _player: PlayerCharacter
var _active: Control = null


func _ready() -> void:
	if hud == null:
		hud = get_parent() as TWFHud
	assert(viewer_ui != null, "PicturePanelBinder: chưa gán 'viewer_ui'")
	assert(puzzle_ui != null, "PicturePanelBinder: chưa gán 'puzzle_ui'")
	if viewer_ui == null or puzzle_ui == null:
		push_error("PicturePanelBinder: thiếu panel, bỏ qua")
		return
	viewer_ui.close_requested.connect(_close_active)
	puzzle_ui.close_requested.connect(_close_active)
	EventBus.picture_view_requested.connect(_on_view_requested)
	EventBus.sliding_puzzle_requested.connect(_on_puzzle_requested)


func is_open() -> bool:
	return _active != null


func _on_view_requested(texture: Texture2D) -> void:
	if is_open() or texture == null:
		return
	_begin(viewer_ui)
	viewer_ui.open_panel(texture)


func _on_puzzle_requested(board: SlidingPuzzleBoard, texture: Texture2D) -> void:
	if is_open() or board == null or texture == null:
		return
	_begin(puzzle_ui)
	puzzle_ui.open_panel(board, texture)


func _begin(panel: Control) -> void:
	_active = panel
	if hud and hud.book and hud.book.visible:
		hud.book.close()
	if hud and hud.world_map and hud.world_map.visible:
		hud.world_map.close()
	if _find_player():
		_player.set_controls_enabled(false)
	EventBus.interact_prompt_hidden.emit()
	CutsceneDirector.hold_world(self)
	CutsceneDirector.protect_player(self)
	if hud:
		hud.set_gameplay_hud_hidden(true, 0.2)


func _close_active() -> void:
	if _active == null:
		return
	if _active == viewer_ui:
		viewer_ui.close_panel()
	else:
		puzzle_ui.close_panel()
	_active = null
	if hud:
		hud.set_gameplay_hud_hidden(false, 0.25)
	CutsceneDirector.unprotect_player(self)
	CutsceneDirector.release_world(self)
	if _player and is_instance_valid(_player):
		_player.set_controls_enabled(true)
	EventBus.picture_panel_closed.emit()


func _find_player() -> bool:
	if _player and is_instance_valid(_player):
		return true
	_player = get_tree().get_first_node_in_group(Constants.Groups.PLAYER) as PlayerCharacter
	if _player == null:
		push_warning("PicturePanelBinder: không tìm thấy Player")
		return false
	return true
