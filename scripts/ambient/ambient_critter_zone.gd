class_name AmbientCritterZone
extends Node3D

## Vùng sinh sinh vật môi trường theo từng khu vực trên map.
## Tự dò mặt đất (nếu bật), tự hồi sinh sau khi sinh vật bay/nhảy đi,
## và tạm dừng xử lý khi người chơi ở xa để tối ưu hiệu năng.

@export var critter_scene: PackedScene
@export var count: int = 4
@export var spawn_radius: float = 7.0
@export var wander_radius: float = 5.0
@export var height_offset: float = 0.0
@export var snap_to_ground: bool = false
@export var respawn_delay: float = 14.0
@export var active_distance: float = 55.0
## Hướng nhảy ưu tiên cho ếch (hướng ra mặt hồ). Vector3.ZERO = tự né ngược người chơi.
@export var preferred_flee_dir: Vector3 = Vector3.ZERO

var _critters: Array[AmbientCritter] = []
var _pending_respawns: Array[float] = []
var _player: Node3D = null
var _check_timer: float = 0.0


func _ready() -> void:
	if critter_scene == null:
		push_warning("AmbientCritterZone (%s): chưa gán critter_scene" % name)
		return
	call_deferred("_spawn_initial")


func _spawn_initial() -> void:
	for i in count:
		_spawn_one()


func _process(delta: float) -> void:
	if not _pending_respawns.is_empty():
		for i in range(_pending_respawns.size() - 1, -1, -1):
			_pending_respawns[i] -= delta
			if _pending_respawns[i] <= 0.0:
				_pending_respawns.remove_at(i)
				if _is_player_far_enough_for_respawn():
					_spawn_one()
				else:
					_pending_respawns.append(4.0)

	_check_timer -= delta
	if _check_timer <= 0.0:
		_check_timer = 0.5
		_update_active_state()


func _spawn_one() -> void:
	if critter_scene == null:
		return
	var critter := critter_scene.instantiate() as AmbientCritter
	if critter == null:
		push_warning("AmbientCritterZone: critter_scene không phải AmbientCritter")
		return

	var pos := _pick_spawn_position()
	critter.home_position = pos
	critter.wander_radius = wander_radius
	critter.preferred_flee_dir = preferred_flee_dir
	add_child(critter)
	critter.global_position = pos
	critter.departed.connect(_on_critter_departed)
	_critters.append(critter)


func _pick_spawn_position() -> Vector3:
	var angle := randf() * TAU
	var r := sqrt(randf()) * spawn_radius
	var p := global_position + Vector3(cos(angle) * r, height_offset, sin(angle) * r)

	if snap_to_ground:
		var space := get_world_3d().direct_space_state
		if space:
			var from := Vector3(p.x, global_position.y + 8.0, p.z)
			var to := Vector3(p.x, global_position.y - 6.0, p.z)
			var query := PhysicsRayQueryParameters3D.create(from, to, 1)
			var hit := space.intersect_ray(query)
			if not hit.is_empty():
				p.y = (hit["position"] as Vector3).y + height_offset
	return p


func _on_critter_departed(critter: AmbientCritter) -> void:
	_critters.erase(critter)
	if respawn_delay > 0.0:
		_pending_respawns.append(respawn_delay + randf_range(-2.0, 3.0))


func _is_player_far_enough_for_respawn() -> bool:
	var player := _get_player()
	if player == null:
		return true
	return player.global_position.distance_to(global_position) > maxf(spawn_radius + 4.0, 10.0)


func _update_active_state() -> void:
	var player := _get_player()
	if player == null:
		return
	var active := player.global_position.distance_to(global_position) <= active_distance
	for i in range(_critters.size() - 1, -1, -1):
		var c := _critters[i]
		if not is_instance_valid(c):
			_critters.remove_at(i)
			continue
		c.set_process(active)
		c.visible = active


func _get_player() -> Node3D:
	if _player == null or not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group(Constants.Groups.PLAYER) as Node3D
	return _player
