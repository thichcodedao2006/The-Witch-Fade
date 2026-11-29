# res://scripts/area/area_transition_zone.gd
class_name AreaTransitionZone
extends Area3D

## Vùng chuyển cảnh khi người chơi bước vào (cổng hang, cửa tổ ong, lối vào dungeon...).
## Thiết lập: Collision Layer trống (0), Collision Mask = layer 2 (player).
## Gán target_scene_path và target_spawn_id trong Inspector khi Scene đích đã sẵn sàng.

## Phát ra mỗi khi người chơi kích hoạt cổng, kể cả khi chưa gán target_scene_path
## (hữu ích để gắn cutscene, hiệu ứng riêng hoặc kiểm thử trước khi có Scene đích).
signal transition_requested(target_scene_path: String, target_spawn_id: String, body: Node3D)

## Đường dẫn tới Scene đích (vd. "res://levels/level1/beehive_interior.tscn").
@export_file("*.tscn") var target_scene_path: String = ""
## Tên Marker3D bên trong node SpawnPoints của Scene đích.
@export var target_spawn_id: String = "Default"
## Bật/tắt cổng. Có thể tắt khi đang khóa theo nhiệm vụ.
@export var enabled: bool = true
## Cờ WorldState bắt buộc phải bật trước khi cho phép đi vào (để trống = luôn mở).
@export var required_flag: String = ""
## Thời gian chờ tối thiểu (giây) giữa 2 lần kích hoạt để tránh gọi trùng.
@export_range(0.0, 5.0, 0.1) var trigger_cooldown: float = 1.0

var _last_trigger_msec: int = -100000


func _ready() -> void:
	monitoring = true
	monitorable = false
	body_entered.connect(_on_body_entered)


func _on_body_entered(body: Node3D) -> void:
	if not enabled:
		return
	if not body.is_in_group(Constants.Groups.PLAYER):
		return
	if not required_flag.is_empty() and not WorldState.is_set(required_flag):
		return

	var now_msec := Time.get_ticks_msec()
	if now_msec - _last_trigger_msec < int(trigger_cooldown * 1000.0):
		return
	_last_trigger_msec = now_msec

	transition_requested.emit(target_scene_path, target_spawn_id, body)

	if target_scene_path.is_empty():
		push_warning("AreaTransitionZone '%s': chưa gán target_scene_path." % name)
		return
	if not ResourceLoader.exists(target_scene_path):
		push_error("AreaTransitionZone '%s': không tìm thấy scene '%s'." % [name, target_scene_path])
		return

	GameManager.change_area.call_deferred(target_scene_path, target_spawn_id)
