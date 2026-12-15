class_name DestructibleObstacle
extends Node3D

## Chướng ngại / vật thể môi trường có thể phá hoặc đốt cháy bằng đòn đánh / kỹ năng.
## Dùng kết hợp với HealthComponent + ObstacleHurtArea3D + StaticBody3D (chặn đường).

signal destroyed(obstacle: DestructibleObstacle)

@export_group("Component")
@export var health: HealthComponent
@export var hurt_area: HurtArea3D
@export var blocker_body: StaticBody3D
@export var visuals: Node3D
@export var burn_particles: GPUParticles3D
@export var destroy_particles: GPUParticles3D

@export_group("Trạng thái thế giới")
## true: lưu vào WorldState để không mọc lại sau khi đổi map / tải save.
@export var persist_destroy: bool = true
## Cờ WorldState riêng. Để trống sẽ tự sinh theo đường dẫn node trong scene.
@export var state_flag: String = ""
## Counter WorldState cộng +1 khi bị phá (dùng cho nhiệm vụ đếm số vật cản, vd. "moc.trial.obstacles_cleared").
@export var counter_flag: String = ""
## true: cho phép phá bằng mọi nguyên tố/đòn đánh (ghi đè required_element trên ObstacleHurtArea3D).
@export var accept_any_element: bool = false
## Thêm vào group Constants.Groups.BURNABLE (dây leo khô, thân cây chết, sáp ong).
@export var is_burnable: bool = true
## true: chỉ phá hủy phần visuals + blocker_body + hurt_area, giữ lại node gốc và các phần cố định (vd. gốc cây).
@export var keep_root_on_destroy: bool = false

@export_group("Gợi ý")
## Vùng gợi ý khi đến gần (vd. QuestZone cú nhắc dùng Hỏa). Bị xoá khi vật đã phá,
## để đi ngang gốc cây còn lại không bật thoại.
@export var hint_zone: Node
## Timeline chạy lần đầu người chơi đánh sai nguyên tố. Trống = không thoại.
@export var rejected_timeline: String = ""
## Cờ "đã nhắc" dùng chung cho mọi vật cùng loại → cả game chỉ nhắc 1 lần.
## Trống = mỗi vật nhắc 1 lần mỗi lần vào map.
@export var rejected_hint_flag: String = ""

@export_group("Phần thưởng khi phá")
@export var reward_gold: int = 0
@export var reward_xp: int = 0
@export var reward_items: Dictionary[StringName, int] = {}

@export_group("Hiệu ứng")
## Màu phủ ban đầu (vd. nhuộm nâu khô cho bụi gai cháy được).
@export var base_tint: Color = Color.WHITE
@export var burn_tint: Color = Color(1.0, 0.44, 0.14)
@export var char_tint: Color = Color(0.18, 0.11, 0.08)
@export_range(0.15, 2.0, 0.05) var destroy_duration: float = 0.6

var _resolved_flag: String = ""
var _is_destroying: bool = false
var _rejected_hinted: bool = false
var _visual_origin: Vector3 = Vector3.ZERO
var _visual_scale: Vector3 = Vector3.ONE
var _surface_mats: Array[StandardMaterial3D] = []
var _surface_base_colors: Array[Color] = []
var _flash_tween: Tween


func _ready() -> void:
	if is_burnable:
		add_to_group(Constants.Groups.BURNABLE)

	if persist_destroy:
		_resolved_flag = state_flag if state_flag != "" else ("obstacle." + String(get_path()).md5_text().left(12))
		if WorldState.is_set(_resolved_flag):
			if keep_root_on_destroy:
				_clear_destructible_parts_immediately()
			else:
				queue_free()
			return

	if visuals != null:
		_visual_origin = visuals.position
		_visual_scale = visuals.scale
		_collect_meshes(visuals)

	if hurt_area != null:
		if accept_any_element and hurt_area is ObstacleHurtArea3D:
			(hurt_area as ObstacleHurtArea3D).required_element = Constants.Element.NONE
		hurt_area.hit_received.connect(_on_hit_received)
		if hurt_area.has_signal(&"hit_rejected"):
			hurt_area.connect(&"hit_rejected", _on_hit_rejected)
	else:
		push_warning("DestructibleObstacle '%s': chưa gán hurt_area" % name)

	if health != null:
		health.died.connect(_on_died)
	else:
		push_warning("DestructibleObstacle '%s': chưa gán health" % name)


func _collect_meshes(node: Node) -> void:
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		if mi.mesh != null:
			var count := mi.mesh.get_surface_count()
			for s in count:
				var src_mat := mi.get_active_material(s)
				var copy: StandardMaterial3D
				if src_mat is StandardMaterial3D:
					copy = (src_mat as StandardMaterial3D).duplicate() as StandardMaterial3D
				else:
					copy = StandardMaterial3D.new()
					copy.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
				mi.set_surface_override_material(s, copy)
				var tinted := copy.albedo_color * base_tint
				copy.albedo_color = tinted
				# Bật emission sẵn (cường độ 0) để lúc trúng đòn chỉ đổi số, không đổi biến thể shader
				# → không biên dịch shader giữa trận (gây khựng); ShaderPrewarm làm nóng luôn biến thể này.
				copy.emission_enabled = true
				copy.emission = burn_tint
				copy.emission_energy_multiplier = 0.0
				_surface_mats.append(copy)
				_surface_base_colors.append(tinted)
	for child in node.get_children():
		_collect_meshes(child)


func _on_hit_received(_result: DamageResult, dealt: float) -> void:
	if _is_destroying or dealt <= 0.0:
		return
	_play_shake(0.11, 0.22)
	_play_burn_pulse()
	if burn_particles != null:
		burn_particles.restart()
		burn_particles.emitting = true


func _on_hit_rejected(packet: DamagePacket) -> void:
	if _is_destroying:
		return
	_play_shake(0.05, 0.14)
	_try_play_rejected_hint(packet)


func _try_play_rejected_hint(packet: DamagePacket) -> void:
	if rejected_timeline == "" or _rejected_hinted:
		return
	if packet == null or packet.source == null or not packet.source.is_in_group(Constants.Groups.PLAYER):
		return
	if rejected_hint_flag != "" and WorldState.is_set(rejected_hint_flag):
		_rejected_hinted = true
		return
	if DialogManager.is_running() or CutsceneDirector.is_playing():
		return
	_rejected_hinted = true
	if rejected_hint_flag != "":
		WorldState.set_flag(rejected_hint_flag, true)
	DialogManager.start(rejected_timeline)


func _on_died() -> void:
	if _is_destroying:
		return
	_is_destroying = true

	_disable_physics()
	_free_hint_zone()

	if persist_destroy and _resolved_flag != "":
		WorldState.set_flag(_resolved_flag, true)
	if counter_flag != "":
		WorldState.add_counter(counter_flag)

	_grant_rewards()
	destroyed.emit(self)

	if burn_particles != null:
		burn_particles.emitting = true
	if destroy_particles != null:
		destroy_particles.restart()
		destroy_particles.emitting = true

	if visuals != null:
		_apply_mesh_tint(burn_tint, 0.75)
		var tw := create_tween().set_parallel(true)
		tw.tween_property(visuals, "scale", Vector3(_visual_scale.x * 0.92, _visual_scale.y * 0.08, _visual_scale.z * 0.92), destroy_duration).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tw.tween_property(visuals, "position", _visual_origin + Vector3(0.0, -0.35, 0.0), destroy_duration).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tw.tween_method(_tween_char_progress, 0.0, 1.0, destroy_duration * 0.75)
		await tw.finished
		visuals.visible = false

	# Chờ hạt lửa/khói tan bớt trước khi giải phóng phần bị phá
	var linger := 0.55 if (destroy_particles != null or burn_particles != null) else 0.05
	await get_tree().create_timer(linger).timeout
	if not is_instance_valid(self):
		return
	if keep_root_on_destroy:
		_clear_destructible_parts_immediately()
	else:
		queue_free()


func _clear_destructible_parts_immediately() -> void:
	_disable_physics()
	_free_hint_zone()
	if visuals != null and is_instance_valid(visuals):
		visuals.queue_free()
	if blocker_body != null and is_instance_valid(blocker_body):
		blocker_body.queue_free()
	if hurt_area != null and is_instance_valid(hurt_area):
		hurt_area.queue_free()
	if burn_particles != null and is_instance_valid(burn_particles):
		burn_particles.queue_free()
	if destroy_particles != null and is_instance_valid(destroy_particles):
		destroy_particles.queue_free()
	if is_in_group(Constants.Groups.BURNABLE):
		remove_from_group(Constants.Groups.BURNABLE)


func _free_hint_zone() -> void:
	if hint_zone != null and is_instance_valid(hint_zone):
		hint_zone.queue_free()
	hint_zone = null


func _disable_physics() -> void:
	if blocker_body != null:
		blocker_body.collision_layer = 0
		for child in blocker_body.get_children():
			if child is CollisionShape3D:
				(child as CollisionShape3D).set_deferred("disabled", true)
	if hurt_area != null:
		hurt_area.collision_layer = 0
		hurt_area.set_deferred("monitoring", false)
		hurt_area.set_deferred("monitorable", false)


func _grant_rewards() -> void:
	var inv := ItemInventory.of_player(get_tree())
	if inv != null:
		if reward_gold > 0:
			inv.add_gold(reward_gold)
		for item_id in reward_items:
			var qty: int = int(reward_items[item_id])
			if qty > 0:
				inv.add(item_id, qty)
	if reward_xp > 0:
		EventBus.xp_granted.emit(reward_xp, self)


func _play_shake(strength: float, duration: float) -> void:
	if visuals == null:
		return
	var tw := create_tween()
	var step := duration * 0.25
	tw.tween_property(visuals, "position", _visual_origin + Vector3(strength, 0.0, -strength * 0.6), step)
	tw.tween_property(visuals, "position", _visual_origin + Vector3(-strength, 0.0, strength * 0.6), step)
	tw.tween_property(visuals, "position", _visual_origin + Vector3(strength * 0.5, 0.0, strength * 0.4), step)
	tw.tween_property(visuals, "position", _visual_origin, step)


func _play_burn_pulse() -> void:
	if _surface_mats.is_empty():
		return
	if _flash_tween != null and _flash_tween.is_valid():
		_flash_tween.kill()
	var hp_ratio := health.get_ratio() if health != null else 1.0
	var charred := Color.WHITE.lerp(char_tint, (1.0 - hp_ratio) * 0.65)
	_apply_mesh_tint(burn_tint, 0.72)
	_flash_tween = create_tween()
	_flash_tween.tween_method(
		func(t: float) -> void:
			_apply_mesh_tint(burn_tint.lerp(charred, t), lerpf(0.72, 0.0, t)),
		0.0, 1.0, 0.32
	)


func _tween_char_progress(t: float) -> void:
	_apply_mesh_tint(burn_tint.lerp(char_tint, t), lerpf(0.85, 0.0, t))


func _apply_mesh_tint(tint: Color, emission_strength: float) -> void:
	for i in _surface_mats.size():
		var mat := _surface_mats[i]
		if not is_instance_valid(mat):
			continue
		mat.albedo_color = _surface_base_colors[i] * tint
		mat.emission = burn_tint
		mat.emission_energy_multiplier = emission_strength if emission_strength > 0.02 else 0.0
