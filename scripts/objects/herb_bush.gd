class_name HerbBush
extends Node3D

## Bụi cây thuốc (Bush_Common_Flowers) cho nhiệm vụ thu thập thảo dược.
## Hỗ trợ 2 cách thu hoạch:
##   1. Tấn công / dùng kỹ năng vào bụi -> bụi rung, rụng hết hoa tím và nảy ra `herb_pickup` để bấm E nhặt.
##   2. Đứng gần bấm E -> bụi rung, rụng hết hoa tím và hái trực tiếp thảo dược vào túi đồ.
## Chống kẹt tiến độ: nếu người chơi đánh rơi `herb_pickup` nhưng chưa nhặt rồi tải lại map,
## lần tải sau bụi vẫn hiện không hoa và sinh sẵn `herb_pickup` bên cạnh.

signal harvested(bush: HerbBush)

@export_group("Dữ liệu")
@export var item_id: StringName = &"bo_thao_duoc"
@export var amount: int = 1
@export var pickup_scene: PackedScene
## Cờ lưu trạng thái đã nhặt/hái xong bó thảo dược của bụi này.
@export var pickup_flag: String = ""
## Khoảng cách văng ra của vật phẩm khi đánh vào bụi cây (mét).
@export var drop_distance: float = 2.35
## Độ cao đỉnh vòng cung khi vật phẩm nảy ra.
@export var drop_arc_height: float = 1.05
## Tên material phần hoa cần ẩn sau khi thu hoạch (khớp bề mặt "Flowers" của Bush_Common_Flowers.gltf).
@export var flower_material_name: String = "Flowers"
## Bật cho các cụm thu hoạch đơn lẻ (Nấm Sương, Dây Leo, Lông Rừng) để ẩn hẳn mô hình khi thu hoạch xong.
@export var hide_visual_on_harvest: bool = false

@export_group("Node trong scene")
@export var bush_visual: Node3D
@export var glow_light: OmniLight3D
@export var harvest_particles: GPUParticles3D
@export var hurt_area: HurtArea3D
@export var health: HealthComponent
@export var interactable: Interactable

var _bush_flag: String = ""
var _harvested := false
var _visual_origin: Vector3 = Vector3.ZERO
var _flower_meshes: Array[Dictionary] = []
var _empty_flower_mat: StandardMaterial3D = null


func _ready() -> void:
	if pickup_flag == "":
		pickup_flag = "herb_pickup." + String(get_path()).md5_text().left(12)
	_bush_flag = pickup_flag + ".bush"

	if bush_visual != null:
		_visual_origin = bush_visual.position
		_cache_flower_surfaces(bush_visual)

	_empty_flower_mat = StandardMaterial3D.new()
	_empty_flower_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_empty_flower_mat.albedo_color = Color(1.0, 1.0, 1.0, 0.0)
	_empty_flower_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED

	if hurt_area != null:
		if hurt_area is ObstacleHurtArea3D:
			(hurt_area as ObstacleHurtArea3D).required_element = Constants.Element.NONE
		hurt_area.hit_received.connect(_on_hit_received)
	if interactable != null:
		interactable.interacted.connect(_on_interacted)

	# Khôi phục trạng thái đã hái / đã đánh rớt
	if WorldState.is_set(pickup_flag):
		_set_harvested_state(true)
	elif WorldState.is_set(_bush_flag):
		_set_harvested_state(true)
		call_deferred("_spawn_dropped_pickup", false)


func _cache_flower_surfaces(node: Node) -> void:
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		if mi.mesh != null:
			var count := mi.mesh.get_surface_count()
			for s in count:
				var mat := mi.get_active_material(s)
				var mat_name := mat.resource_name if mat != null else ""
				if mat_name == flower_material_name or (count > 1 and s == 1 and mat_name == ""):
					_flower_meshes.append({ "mesh": mi, "surface": s })
	for child in node.get_children():
		_cache_flower_surfaces(child)


func _on_hit_received(_result: DamageResult, dealt: float) -> void:
	if _harvested or dealt <= 0.0:
		return
	_harvest_by_attack()


func _on_interacted(by: Node3D) -> void:
	if _harvested:
		return
	_harvest_directly(by)


func _harvest_by_attack() -> void:
	_harvested = true
	WorldState.set_flag(_bush_flag, true)
	_play_harvest_fx()
	_set_harvested_state(false)
	_spawn_dropped_pickup(true)
	harvested.emit(self)


func _harvest_directly(by: Node3D) -> void:
	var inv := ItemInventory.of_player(get_tree())
	if inv == null or inv.add(item_id, amount) <= 0:
		return
	_harvested = true
	WorldState.set_flag(_bush_flag, true)
	WorldState.set_flag(pickup_flag, true)
	ItemFlyVfx.collect(get_parent(), item_id, global_position + Vector3.UP * 0.65, by)
	_play_harvest_fx()
	_set_harvested_state(false)
	harvested.emit(self)


func _set_harvested_state(instant: bool) -> void:
	_harvested = true
	if interactable != null:
		interactable.enabled = false
		if not instant:
			interactable.hide_interact()
	if hurt_area != null:
		hurt_area.collision_layer = 0
		hurt_area.set_deferred("monitoring", false)
		hurt_area.set_deferred("monitorable", false)
	if glow_light != null:
		if instant:
			glow_light.visible = false
		else:
			var tw := create_tween()
			tw.tween_property(glow_light, "light_energy", 0.0, 0.25)
			tw.tween_callback(func():
				if is_instance_valid(glow_light):
					glow_light.visible = false
			)
	_hide_flowers()


func _hide_flowers() -> void:
	if hide_visual_on_harvest and bush_visual != null:
		bush_visual.visible = false
		return
	for entry in _flower_meshes:
		var mi: MeshInstance3D = entry["mesh"]
		var surf: int = entry["surface"]
		if is_instance_valid(mi):
			mi.set_surface_override_material(surf, _empty_flower_mat)


func _play_harvest_fx() -> void:
	if harvest_particles != null:
		harvest_particles.restart()
		harvest_particles.emitting = true
	if bush_visual == null:
		return
	var tw := create_tween()
	tw.tween_property(bush_visual, "position", _visual_origin + Vector3(0.09, 0.0, -0.06), 0.06)
	tw.tween_property(bush_visual, "position", _visual_origin + Vector3(-0.09, 0.0, 0.06), 0.06)
	tw.tween_property(bush_visual, "position", _visual_origin + Vector3(0.04, 0.0, 0.03), 0.06)
	tw.tween_property(bush_visual, "position", _visual_origin, 0.06)


func _spawn_dropped_pickup(animate_pop: bool) -> void:
	if pickup_scene == null:
		push_warning("HerbBush '%s': chưa gán pickup_scene" % name)
		return
	var parent_node := get_parent() if get_parent() != null else get_tree().current_scene
	if parent_node == null:
		return

	var pickup := pickup_scene.instantiate() as Node3D
	if pickup == null:
		return
	pickup.set(&"item_id", item_id)
	pickup.set(&"amount", amount)
	pickup.set(&"pickup_flag", pickup_flag)
	parent_node.add_child(pickup)

	# Rơi lệch nhẹ về phía người chơi (hoặc ngẫu nhiên quanh bụi)
	var drop_dir := Vector3(0.0, 0.0, 1.0)
	var player := get_tree().get_first_node_in_group(Constants.Groups.PLAYER) as Node3D
	if player != null:
		var to_p := player.global_position - global_position
		to_p.y = 0.0
		if to_p.length_squared() > 0.04:
			drop_dir = to_p.normalized()
	else:
		var a := randf() * TAU
		drop_dir = Vector3(cos(a), 0.0, sin(a))

	var start_pos := global_position + Vector3(0.0, 0.65, 0.0)
	var land_pos := global_position + drop_dir * drop_distance
	land_pos.y = global_position.y

	if not animate_pop:
		pickup.global_position = land_pos
		return

	pickup.global_position = start_pos
	var tw := pickup.create_tween()
	tw.tween_method(
		func(t: float) -> void:
			if not is_instance_valid(pickup):
				return
			var p := start_pos.lerp(land_pos, t)
			p.y += sin(t * PI) * drop_arc_height
			pickup.global_position = p,
		0.0, 1.0, 0.42
	).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
