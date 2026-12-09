class_name EliteBeeGuardController
extends Node3D

## Quản lý nhóm cận vệ Tầng 3 trước cửa Tổ Ong (2 Ong Tinh Anh + 3 Ong thường).
## Cơ chế bảo toàn con Ong Tinh Anh sống cuối cùng:
## - Đặt min_health = 1.0 cho cả 2 con Ong Tinh Anh ngay từ đầu để tránh bị 1 đòn AoE/Ulti giết cả hai cùng lúc.
## - Khi 1 trong 2 con tụt về <= 1 HP và vẫn còn ít nhất 1 con Tinh Anh khác > 1 HP:
##   thả min_health = 0.0 để con đó chết bình thường (rơi thưởng Sáp Ong Cứng + XP).
## - Khi chỉ còn đúng 1 con Tinh Anh sống và máu nó xuống <= retreat_health_ratio (25%):
##   giữ sống nó, vô hiệu hóa nhận sát thương, lưu lại tham chiếu `retreating_elite`,
##   và bật `retreat_trigger_flag` để chạy Cutscene Ong Tinh Anh rút vào hang!

@export var retreat_trigger_flag: String = "moc.khu1.t3_elite_retreat_trigger"
@export var retreated_flag: String = "moc.khu1.t3_elite_retreated"
@export_range(0.05, 0.6, 0.05) var retreat_health_ratio: float = 0.25
@export var shared_aggro: bool = true

var _elites: Array[EnemyCharacter] = []
var _escorts: Array[EnemyCharacter] = []
var _retreat_triggered: bool = false
var retreating_elite: EnemyCharacter = null


func _ready() -> void:
	if WorldState.is_set(retreated_flag) or WorldState.is_set("moc.hive.found"):
		queue_free()
		return

	for child in find_children("*", "EnemyCharacter", true, false):
		var e := child as EnemyCharacter
		if e == null:
			continue
		if shared_aggro and not e.alerted.is_connected(_on_member_alerted):
			e.alerted.connect(_on_member_alerted)
		if e.data != null and e.data.id == &"elite_bee":
			_elites.append(e)
			if e.health != null:
				e.health.min_health = 1.0
				e.health.health_changed.connect(_on_elite_health_changed.bind(e))
		else:
			_escorts.append(e)

	EventBus.entity_died.connect(_on_entity_died)


func get_remaining_escorts() -> Array[EnemyCharacter]:
	var list: Array[EnemyCharacter] = []
	for e in _escorts:
		if is_instance_valid(e) and (e.health == null or not e.health.is_dead):
			list.append(e)
	return list


func _on_member_alerted(new_target: Node3D) -> void:
	if _retreat_triggered:
		return
	for e in _elites:
		if is_instance_valid(e) and (e.health == null or not e.health.is_dead):
			e.alert(new_target)
	for e in _escorts:
		if is_instance_valid(e) and (e.health == null or not e.health.is_dead):
			e.alert(new_target)


func _on_elite_health_changed(current: float, max_value: float, elite: EnemyCharacter) -> void:
	if _retreat_triggered or not is_instance_valid(elite) or elite.health == null or elite.health.is_dead:
		return

	var alive_elites := _get_alive_elites()
	# Còn >= 2 con Tinh Anh: nếu con này bị đánh xuống sàn 1 HP → cho nó chết bình thường!
	if alive_elites.size() >= 2:
		if current <= 1.05:
			elite.health.min_health = 0.0
			elite.kill()
		return

	# Chỉ còn đúng 1 con Tinh Anh sống cuối cùng: giữ bất tử ở 1 HP và kích hoạt cutscene khi <= 25% HP
	var ratio := current / maxf(max_value, 1.0)
	if ratio <= retreat_health_ratio:
		_trigger_retreat(elite)


func _on_entity_died(entity: Node, _killer: Node) -> void:
	if _retreat_triggered:
		return
	if not _elites.has(entity):
		return
	var alive_elites := _get_alive_elites()
	if alive_elites.size() == 1:
		var last_one := alive_elites[0]
		if last_one.health != null:
			last_one.health.min_health = 1.0
			if last_one.health.get_ratio() <= retreat_health_ratio:
				_trigger_retreat(last_one)


func _get_alive_elites() -> Array[EnemyCharacter]:
	var alive: Array[EnemyCharacter] = []
	for e in _elites:
		if is_instance_valid(e) and (e.health == null or not e.health.is_dead):
			alive.append(e)
	return alive


func _trigger_retreat(elite: EnemyCharacter) -> void:
	if _retreat_triggered:
		return
	_retreat_triggered = true
	retreating_elite = elite

	# Tắt hoàn toàn khả năng nhận sát thương & tấn công của con Ong Tinh Anh cuối cùng
	if elite.health != null:
		elite.health.min_health = 1.0
	if elite.hurt_area != null:
		elite.hurt_area.set_deferred("monitorable", false)
		elite.hurt_area.set_deferred("monitoring", false)
	elite.disable_check_player_in_sight()
	elite.target = null
	elite.stop_moving()
	elite.velocity = Vector3.ZERO

	# Xóa sạch chớp trắng và hiệu ứng trạng thái dính trên Ong Tinh Anh & ong hộ vệ trước cutscene
	_clear_visual_effects(elite)
	for esc in get_remaining_escorts():
		if esc.hurt_area != null:
			esc.hurt_area.set_deferred("monitorable", false)
		esc.disable_check_player_in_sight()
		esc.target = null
		esc.stop_moving()
		esc.velocity = Vector3.ZERO
		_clear_visual_effects(esc)

	# Thưởng thêm 1 Sáp Ong Cứng rơi ra khi đánh bại nhóm Ong Tinh Anh (dự phòng cho 03B)
	if not QuestManager.is_done(&"mq_moc_03b"):
		var inv := ItemInventory.of_player(get_tree())
		if inv != null:
			inv.add(&"sap_ong_cung", 1)

	# Đợi hết frame nhận đòn hiện tại (tránh _on_hit_received áp HitFlash/Status sau khi cutscene freeze)
	_emit_retreat_trigger.call_deferred()


func _emit_retreat_trigger() -> void:
	if not is_inside_tree():
		return
	if is_instance_valid(retreating_elite):
		_clear_visual_effects(retreating_elite)
	for esc in get_remaining_escorts():
		_clear_visual_effects(esc)
	if retreat_trigger_flag != "":
		WorldState.set_flag(retreat_trigger_flag, true)


func _clear_visual_effects(e: EnemyCharacter) -> void:
	if not is_instance_valid(e):
		return
	if e.hit_flash != null:
		e.hit_flash.reset()
	if e.sprite != null and e.sprite.material_override is ShaderMaterial:
		(e.sprite.material_override as ShaderMaterial).set_shader_parameter("flash_amount", 0.0)
	if e.status != null:
		e.status.clear()
	for child in e.get_children():
		if child is AnimatedSprite3D or child.has_method("finish"):
			child.queue_free()
