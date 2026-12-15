class_name CaveDoorPuzzleController
extends Node3D

## Điều phối câu đố ghép tranh Mộc Hươu & cánh cửa cổ dẫn vào Mật thất Giếng Thiêng (MQ-MOC-06B).
## - Bên trái cửa: tranh gốc — tương tác mở panel xem tranh cỡ lớn.
## - Bên phải cửa: tranh bị xáo (thứ tự cố định SCRAMBLE) — tương tác mở panel ghép tranh trượt 3×3.
##   Mặt tranh trên vách vẽ đúng thứ tự mảnh hiện tại (shader picture_slide_tiles, uniform cell_tile).
## - Ghép xong và panel đã đóng: lưu cờ WorldState door_opened_flag, rung nhẹ, hạ cánh cửa đá mở lối vĩnh viễn.
## Thứ tự mảnh ghép dở chỉ giữ trong lúc còn ở trong hang (không lưu save).

signal door_opened

## Chuỗi xáo cố định áp lên tranh đã ghép (luôn giải được). Kết quả [1,0,2, 6,7,4, 3,5,_]: lời giải ngắn nhất 20 bước.
const SCRAMBLE: Array[Vector2i] = [
	Vector2i.DOWN, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.RIGHT, Vector2i.UP, Vector2i.UP,
	Vector2i.LEFT, Vector2i.LEFT, Vector2i.DOWN, Vector2i.DOWN, Vector2i.RIGHT, Vector2i.UP,
	Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT, Vector2i.LEFT, Vector2i.UP, Vector2i.UP,
	Vector2i.RIGHT, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT, Vector2i.UP, Vector2i.LEFT,
]

@export var door_opened_flag: String = "moc.cave.door_opened"
@export var door_drop_distance: float = 4.95
@export var door_open_duration: float = 1.65
@export var picture_texture: Texture2D

@export_group("Mặt tranh sáng khi giải")
@export var solved_glow_peak: float = 1.2
@export var solved_glow_rest: float = 0.35
@export var solved_glow_time: float = 1.4

@export_group("Tham chiếu Node")
@export var original_interactable: Interactable
@export var puzzle_interactable: Interactable
@export var puzzle_picture_mesh: MeshInstance3D
@export var door_mesh: Node3D
@export var door_blocker: StaticBody3D
@export var door_glow_light: OmniLight3D

var board: SlidingPuzzleBoard

var _is_open: bool = false
var _pending_open: bool = false
var _door_closed_y: float = 0.0
var _picture_mat: ShaderMaterial


func _ready() -> void:
	assert(picture_texture != null, "CaveDoorPuzzleController: chưa gán 'picture_texture'")
	assert(original_interactable != null, "CaveDoorPuzzleController: chưa gán 'original_interactable'")
	assert(puzzle_interactable != null, "CaveDoorPuzzleController: chưa gán 'puzzle_interactable'")
	assert(puzzle_picture_mesh != null, "CaveDoorPuzzleController: chưa gán 'puzzle_picture_mesh'")

	if door_mesh != null:
		_door_closed_y = door_mesh.position.y

	board = SlidingPuzzleBoard.new()
	board.apply_directions(SCRAMBLE)
	board.changed.connect(_push_tiles)
	board.solved.connect(_on_board_solved)
	_picture_mat = _make_unique_picture_material()
	_push_tiles()

	if original_interactable != null:
		original_interactable.prompt_text = "Xem bức tranh cổ"
		original_interactable.interacted.connect(_on_original_interacted)
	if puzzle_interactable != null:
		puzzle_interactable.prompt_text = "Ghép bức tranh"
		puzzle_interactable.interacted.connect(_on_puzzle_interacted)
	EventBus.picture_panel_closed.connect(_on_picture_panel_closed)

	if door_opened_flag != "" and WorldState.is_set(door_opened_flag):
		_apply_opened_immediate()


## Material mặt tranh dùng riêng cho node này (ghi cell_tile mỗi lần trượt không ảnh hưởng chỗ khác).
func _make_unique_picture_material() -> ShaderMaterial:
	if puzzle_picture_mesh == null:
		return null
	var mat := puzzle_picture_mesh.get_surface_override_material(0) as ShaderMaterial
	if mat == null and puzzle_picture_mesh.mesh != null:
		mat = puzzle_picture_mesh.mesh.surface_get_material(0) as ShaderMaterial
	if mat == null:
		push_error("CaveDoorPuzzleController: mặt tranh chưa có ShaderMaterial picture_slide_tiles")
		return null
	mat = mat.duplicate() as ShaderMaterial
	puzzle_picture_mesh.set_surface_override_material(0, mat)
	return mat


func _push_tiles() -> void:
	if _picture_mat != null:
		_picture_mat.set_shader_parameter(&"cell_tile", PackedInt32Array(board.cells))


func _on_original_interacted(_by: Node3D) -> void:
	EventBus.picture_view_requested.emit(picture_texture)


func _on_puzzle_interacted(_by: Node3D) -> void:
	if _is_open:
		return
	EventBus.sliding_puzzle_requested.emit(board, picture_texture)


func _on_board_solved() -> void:
	_pending_open = true


## Mở cửa sau khi panel ghép đã đóng hẳn (tự đóng sau hiệu ứng, hoặc người chơi bấm Esc giữa chừng).
func _on_picture_panel_closed() -> void:
	if _pending_open and not _is_open:
		_open_door_animated()


func _open_door_animated() -> void:
	_is_open = true
	_pending_open = false
	if door_opened_flag != "":
		WorldState.set_flag(door_opened_flag, true)

	_lock_puzzle()
	if _picture_mat != null:
		_picture_mat.set_shader_parameter(&"glow", 0.0)
		var gtw := create_tween()
		gtw.tween_method(_set_picture_glow, 0.0, solved_glow_peak, solved_glow_time * 0.35)
		gtw.tween_method(_set_picture_glow, solved_glow_peak, solved_glow_rest, solved_glow_time * 0.65)

	ScreenFX.shake(7.0)
	ScreenFX.rumble(3.5, door_open_duration * 0.85)

	if door_glow_light != null:
		door_glow_light.visible = true
		door_glow_light.light_energy = 2.4

	if door_mesh != null:
		var tw := create_tween()
		tw.tween_property(door_mesh, "position:y", _door_closed_y - door_drop_distance, door_open_duration) \
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		tw.tween_callback(_finish_door_open)
	else:
		_finish_door_open()

	EventBus.toast_requested.emit(
		null,
		"Cánh cửa cổ đã mở!",
		"Lối vào Mật thất Giếng Thiêng phía sau đã khai thông.",
		"normal"
	)
	door_opened.emit()


func _set_picture_glow(v: float) -> void:
	if _picture_mat != null:
		_picture_mat.set_shader_parameter(&"glow", v)


func _lock_puzzle() -> void:
	if puzzle_interactable != null:
		puzzle_interactable.enabled = false
		puzzle_interactable.hide_interact()


func _finish_door_open() -> void:
	_set_blocker_enabled(false)
	if door_mesh != null:
		door_mesh.visible = false
	if door_glow_light != null:
		var tw := create_tween()
		tw.tween_property(door_glow_light, "light_energy", 0.35, 0.8)


func _apply_opened_immediate() -> void:
	_is_open = true
	_pending_open = false
	board.reset_solved()
	_set_picture_glow(solved_glow_rest)
	_lock_puzzle()
	_set_blocker_enabled(false)
	if door_mesh != null:
		door_mesh.position.y = _door_closed_y - door_drop_distance
		door_mesh.visible = false
	if door_glow_light != null:
		door_glow_light.visible = true
		door_glow_light.light_energy = 0.35


func _set_blocker_enabled(enabled: bool) -> void:
	if door_blocker == null:
		return
	door_blocker.collision_layer = 1 if enabled else 0
	for child in door_blocker.get_children():
		if child is CollisionShape3D:
			(child as CollisionShape3D).set_deferred("disabled", not enabled)
