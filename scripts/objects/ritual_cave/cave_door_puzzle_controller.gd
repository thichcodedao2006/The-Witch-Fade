class_name CaveDoorPuzzleController
extends Node3D

## Điều phối câu đố 4 bệ đá sinh trưởng & cánh cửa cổ dẫn vào Mật thất Giếng Thiêng (MQ-MOC-06B).
## - Thứ tự đúng từ trái sang phải: [0: Hạt giống, 1: Nảy mầm, 2: Cây non, 3: Cây trưởng thành].
## - Ban đầu xáo cố định [2, 0, 3, 1].
## - Khi đúng cả 4 bệ: lưu cờ WorldState door_opened_flag, rung nhẹ, hạ cánh cửa đá xuống sàn mở lối vĩnh viễn.

signal door_opened

const SOLUTION: Array[int] = [0, 1, 2, 3]
const INITIAL_SCRAMBLE: Array[int] = [2, 0, 3, 1]

@export var door_opened_flag: String = "moc.cave.door_opened"
@export var door_drop_distance: float = 4.95
@export var door_open_duration: float = 1.65

@export_group("Tham chiếu Node")
@export var pedestals: Array[Node3D] = []
@export var door_mesh: Node3D
@export var door_blocker: StaticBody3D
@export var relief_interactable: Interactable
@export var door_glow_light: OmniLight3D

var _is_open: bool = false
var _door_closed_y: float = 0.0


func _ready() -> void:
	if door_mesh != null:
		_door_closed_y = door_mesh.position.y

	for i in pedestals.size():
		var p: Variant = pedestals[i]
		if p == null:
			continue
		p.pedestal_index = i
		if not p.symbol_changed.is_connected(_on_pedestal_changed):
			p.symbol_changed.connect(_on_pedestal_changed)

	if relief_interactable != null:
		relief_interactable.prompt_text = "Xem bia phù điêu"
		if not relief_interactable.interacted.is_connected(_on_relief_interacted):
			relief_interactable.interacted.connect(_on_relief_interacted)

	if door_opened_flag != "" and WorldState.is_set(door_opened_flag):
		_apply_opened_immediate()
	else:
		for i in pedestals.size():
			var p: Variant = pedestals[i]
			if p != null:
				p.set_symbol(INITIAL_SCRAMBLE[i % INITIAL_SCRAMBLE.size()], false)
				p.set_locked(false)


func _on_relief_interacted(_by: Node3D) -> void:
	EventBus.toast_requested.emit(
		null,
		"Bia phù điêu cổ",
		"Thứ tự sinh trưởng từ trái sang phải: Hạt giống → Nảy mầm → Cây non → Cây trưởng thành.",
		"normal"
	)


func _on_pedestal_changed(_idx: int, _sym: int) -> void:
	if _is_open or pedestals.size() < SOLUTION.size():
		return
	for i in SOLUTION.size():
		var p: Variant = pedestals[i]
		if p == null or p.current_symbol != SOLUTION[i]:
			return
	_open_door_animated()


func _open_door_animated() -> void:
	_is_open = true
	if door_opened_flag != "":
		WorldState.set_flag(door_opened_flag, true)

	for p: Variant in pedestals:
		if p != null:
			p.set_locked(true)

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


func _finish_door_open() -> void:
	_set_blocker_enabled(false)
	if door_mesh != null:
		door_mesh.visible = false
	if door_glow_light != null:
		var tw := create_tween()
		tw.tween_property(door_glow_light, "light_energy", 0.35, 0.8)


func _apply_opened_immediate() -> void:
	_is_open = true
	_set_blocker_enabled(false)
	if door_mesh != null:
		door_mesh.position.y = _door_closed_y - door_drop_distance
		door_mesh.visible = false
	if door_glow_light != null:
		door_glow_light.visible = true
		door_glow_light.light_energy = 0.35
	for i in pedestals.size():
		var p: Variant = pedestals[i]
		if p != null:
			p.set_symbol(SOLUTION[i % SOLUTION.size()], false)
			p.set_locked(true)


func _set_blocker_enabled(enabled: bool) -> void:
	if door_blocker == null:
		return
	door_blocker.collision_layer = 1 if enabled else 0
	for child in door_blocker.get_children():
		if child is CollisionShape3D:
			(child as CollisionShape3D).set_deferred("disabled", not enabled)
