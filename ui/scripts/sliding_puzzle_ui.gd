class_name TWFSlidingPuzzleUI
extends Control

## Panel ghép tranh trượt: chỉ có bàn N×N và nút ✕ (không gợi ý, không đếm bước).
## Thao tác trực tiếp trên SlidingPuzzleBoard của bên gọi (CaveDoorPuzzleController) — đóng / mở lại vẫn giữ thứ tự mảnh.
## Bấm chuột vào mảnh sát ô trống, hoặc action left/right/up/down (mảnh trượt theo hướng bấm vào ô trống).
## Không tự đóng: phát close_requested để PicturePanelBinder trả điều khiển cho người chơi.

signal close_requested

@export var fade_time: float = 0.2
@export var slide_time: float = 0.12
@export var tile_gap: float = 6.0
## Mảnh cuối hiện dần khi ghép xong (giây).
@export var last_tile_fade_time: float = 0.35
## Thời gian cả bàn sáng lên rồi dịu lại trước khi panel tự đóng (giây).
@export var solve_flash_time: float = 0.8
@export var solve_flash_color := Color(1.55, 1.6, 1.5, 1.0)

@export_group("Nút Hoàn thành (test)")
## Hiện nút "Hoàn thành" dưới bàn ghép để giải ngay.
@export var show_complete_button: bool = true
## Chỉ hiện khi chạy bản debug (từ editor). Bản export cho người chơi sẽ không có nút.
@export var complete_button_debug_only: bool = true

@onready var board_root: Control = $Frame/Board
@onready var close_btn: Button = $CloseBtn

var _board: SlidingPuzzleBoard
var _tiles: Array[TextureRect] = []
var _tile_size := Vector2.ZERO
var _locked := false
var _slide_tween: Tween
var _fade_tween: Tween
var _solve_tween: Tween
var _complete_btn: Button

const DIR_ACTIONS: Array = [
	[&"left", Vector2i.LEFT], [&"ui_left", Vector2i.LEFT],
	[&"right", Vector2i.RIGHT], [&"ui_right", Vector2i.RIGHT],
	[&"up", Vector2i.UP], [&"ui_up", Vector2i.UP],
	[&"down", Vector2i.DOWN], [&"ui_down", Vector2i.DOWN],
]


func _ready() -> void:
	add_to_group(&"esc_menu_blocker")    # đang ghép tranh thì Esc không bật menu Cài đặt
	visible = false
	close_btn.pressed.connect(_request_close)
	_setup_complete_button()
	for child in board_root.get_children():
		var t := child as TextureRect
		if t != null:
			_tiles.append(t)
			t.gui_input.connect(_on_tile_gui_input.bind(_tiles.size() - 1))
	assert(_tiles.size() == 9, "TWFSlidingPuzzleUI: Board cần đúng 9 TextureRect Tile0..Tile8")


func open_panel(board: SlidingPuzzleBoard, texture: Texture2D) -> void:
	assert(board != null and texture != null, "TWFSlidingPuzzleUI: thiếu board hoặc texture")
	assert(board.cells.size() == _tiles.size(), "TWFSlidingPuzzleUI: board phải %d ô" % _tiles.size())
	_bind_board(board)
	_apply_texture(texture)
	_locked = board.is_solved()
	if _complete_btn:
		_complete_btn.visible = not _locked
	board_root.modulate = Color.WHITE
	var n := _board.grid_size
	# Dùng kích thước tối thiểu (cố định trong scene): lúc panel còn ẩn, container chưa chắc đã xếp lại size.
	_tile_size = (board_root.custom_minimum_size - Vector2.ONE * tile_gap * float(n - 1)) / float(n)
	for t in _tiles:
		t.size = _tile_size
		t.modulate.a = 1.0
	_snap_tiles()
	visible = true
	if _fade_tween and _fade_tween.is_valid():
		_fade_tween.kill()
	modulate.a = 0.0
	_fade_tween = create_tween()
	_fade_tween.tween_property(self, "modulate:a", 1.0, fade_time).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


func close_panel() -> void:
	for tw in [_fade_tween, _slide_tween, _solve_tween]:
		if tw and (tw as Tween).is_valid():
			(tw as Tween).kill()
	visible = false
	modulate.a = 1.0
	board_root.modulate = Color.WHITE
	if _board:
		_snap_tiles()


func _bind_board(board: SlidingPuzzleBoard) -> void:
	if _board == board:
		return
	if _board:
		_board.changed.disconnect(_on_board_changed)
		_board.solved.disconnect(_on_board_solved)
	_board = board
	_board.changed.connect(_on_board_changed)
	_board.solved.connect(_on_board_solved)


func _apply_texture(texture: Texture2D) -> void:
	var n := _board.grid_size
	var region := Vector2(texture.get_size()) / float(n)
	for id in _tiles.size():
		var atlas := AtlasTexture.new()
		atlas.atlas = texture
		atlas.region = Rect2(Vector2(id % n, id / n) * region, region)
		_tiles[id].texture = atlas


func _cell_pos(cell: int) -> Vector2:
	var n := _board.grid_size
	return Vector2(cell % n, cell / n) * (_tile_size + Vector2.ONE * tile_gap)


func _tile_target(id: int) -> Vector2:
	var cell := _board.cells.find(id)
	return _cell_pos(cell if cell >= 0 else _board.empty_cell())


## Đặt mọi mảnh ngay vào chỗ của nó trên board (dừng tween trượt dở).
func _snap_tiles() -> void:
	if _slide_tween and _slide_tween.is_valid():
		_slide_tween.kill()
	var last_id := _tiles.size() - 1
	for id in _tiles.size():
		_tiles[id].position = _tile_target(id)
	# Mảnh cuối chỉ hiện khi tranh đã ghép xong (ô trống nằm ở chỗ của nó).
	_tiles[last_id].visible = _board.is_solved()


func _on_board_changed() -> void:
	if not is_visible_in_tree():
		_snap_tiles()
		return
	if _slide_tween and _slide_tween.is_valid():
		_slide_tween.kill()
	_slide_tween = create_tween().set_parallel(true)
	var any := false
	for id in _tiles.size() - 1:
		var target := _tile_target(id)
		if _tiles[id].position != target:
			any = true
			_slide_tween.tween_property(_tiles[id], "position", target, slide_time) \
				.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	if not any:
		_slide_tween.kill()


func _on_board_solved() -> void:
	_locked = true
	if not is_visible_in_tree():
		return
	var last := _tiles[_tiles.size() - 1]
	last.position = _tile_target(_tiles.size() - 1)
	last.modulate.a = 0.0
	last.visible = true
	if _solve_tween and _solve_tween.is_valid():
		_solve_tween.kill()
	_solve_tween = create_tween()
	_solve_tween.tween_interval(slide_time)
	_solve_tween.tween_property(last, "modulate:a", 1.0, last_tile_fade_time)
	_solve_tween.tween_property(board_root, "modulate", solve_flash_color, solve_flash_time * 0.4) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	_solve_tween.tween_property(board_root, "modulate", Color.WHITE, solve_flash_time * 0.6) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_solve_tween.tween_callback(_request_close)


func _try_move_cell(cell: int) -> void:
	if _locked or _board == null:
		return
	_snap_tiles()
	_board.move(cell)


func _try_move_dir(dir: Vector2i) -> void:
	if _locked or _board == null:
		return
	_snap_tiles()
	_board.move_toward_empty(dir)


func _on_tile_gui_input(e: InputEvent, id: int) -> void:
	var mb := e as InputEventMouseButton
	if mb and mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
		accept_event()
		_try_move_cell(_board.cells.find(id))


func _setup_complete_button() -> void:
	if not show_complete_button:
		return
	if complete_button_debug_only and not OS.is_debug_build():
		return
	_complete_btn = Button.new()
	_complete_btn.name = "CompleteBtn"
	_complete_btn.text = "Hoàn thành"
	_complete_btn.focus_mode = Control.FOCUS_NONE     # không bị phím interact/Enter bấm nhầm
	_complete_btn.custom_minimum_size = Vector2(220, 52)
	add_child(_complete_btn)                           # thêm sau Frame → nằm trên cùng, bấm được
	# Neo giữa cạnh dưới màn hình, cách mép 24px (khung tranh kết thúc ở ~957px với màn 1080p)
	_complete_btn.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM, Control.PRESET_MODE_MINSIZE, 24)
	_complete_btn.pressed.connect(_on_complete_pressed)


func _on_complete_pressed() -> void:
	if _locked or _board == null:
		return
	_complete_btn.visible = false
	_snap_tiles()
	_board.force_solve()    # → _on_board_changed (trượt mảnh) + _on_board_solved (sáng, tự đóng) → cửa mở


func _request_close() -> void:
	close_requested.emit()


func _unhandled_input(e: InputEvent) -> void:
	if not is_visible_in_tree():
		return
	if e.is_action_pressed(&"ui_cancel") or e.is_action_pressed(&"interact"):
		_request_close()
	else:
		for pair in DIR_ACTIONS:
			if e.is_action_pressed(pair[0], true):
				_try_move_dir(pair[1])
				break
	get_viewport().set_input_as_handled()      # đang ghép tranh: nuốt mọi phím
