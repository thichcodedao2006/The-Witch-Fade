class_name SummitWoodStagController
extends Node3D

## Điều phối sự kiện đỉnh núi cao nhất & trận Boss cuối Mộc Hươu (MQ-MOC-08) mà KHÔNG sửa wood_stag.gd:
## - Trước khi xong nghi lễ MQ-MOC-07 (moc.ritual.done) hoặc sau khi đã thắng (moc.summit.stag_defeated):
##   đỉnh núi trống yên bình, Mộc Hươu không xuất hiện, rào rễ cây mở.
## - Lần đầu bước lên đỉnh sau MQ-MOC-07:
##   bật cờ moc.summit.reached + moc.summit.intro_seen → trời tối sầm, rung đất, hàng rào rễ cây BossArenaBarrier
##   khóa cầu thang vào đỉnh, Mộc Hươu xuất hiện giữa cao nguyên và bắt đầu trận chiến.
## - Nếu người chơi gục ngã: GameManager hồi sinh tại trụ Checkpoint cạnh Miếu (nạp lại wood.tscn).
##   Khi quay lại đỉnh: chỉ chạy cảnh trời tối rút gọn (~1.8 s), khóa rào, Mộc Hươu xuất hiện lại đầy máu.
## - Khi đánh bại Mộc Hươu: chớp sáng thanh tẩy, trời sáng trở lại, hàng rào rễ cây rút xuống mở lối,
##   bật moc.summit.stag_defeated (MQ-MOC-08 chuyển trạng thái sẵn sàng báo cáo Chủ thành).

@export var wood_stag_scene: PackedScene
@export var boss_spawn_point: Marker3D
@export var trigger_area: Area3D
@export var barrier: BossArenaBarrier
@export var intro_cam: Node3D

@export_group("Cờ WorldState")
@export var ritual_done_flag: String = "moc.ritual.done"
@export var summit_reached_flag: String = "moc.summit.reached"
@export var intro_seen_flag: String = "moc.summit.intro_seen"
@export var defeat_flag: String = "moc.summit.stag_defeated"

var _boss: EnemyCharacter = null
var _fight_started: bool = false
var _dimmed_by_us: bool = false


func _ready() -> void:
	if trigger_area != null and not trigger_area.body_entered.is_connected(_on_trigger_entered):
		trigger_area.body_entered.connect(_on_trigger_entered)
	if not EventBus.entity_died.is_connected(_on_entity_died):
		EventBus.entity_died.connect(_on_entity_died)


func _exit_tree() -> void:
	if _dimmed_by_us:
		_dimmed_by_us = false
		ScreenFX.undim(0.15)


func _on_trigger_entered(body: Node3D) -> void:
	if _fight_started or body == null or not body.is_in_group(Constants.Groups.PLAYER):
		return
	if CutsceneDirector.is_playing() or DialogManager.is_running():
		return
	if ritual_done_flag != "" and not WorldState.is_set(ritual_done_flag):
		return
	if defeat_flag != "" and WorldState.is_set(defeat_flag):
		return
	if wood_stag_scene == null:
		push_warning("SummitWoodStagController: chưa gán wood_stag_scene")
		return

	_fight_started = true
	var is_retry: bool = WorldState.is_set(intro_seen_flag)
	WorldState.set_flag(summit_reached_flag, true)
	WorldState.set_flag(intro_seen_flag, true)

	if is_retry:
		_play_short_reengage(body)
	else:
		_play_first_summon_intro(body)


func _play_first_summon_intro(player: Node3D) -> void:
	if player.has_method("set_controls_enabled"):
		player.set_controls_enabled(false)
	CutsceneDirector.protect_player(self)
	CutsceneDirector.hide_hud(self)
	EventBus.interact_prompt_hidden.emit()

	var lb := _get_letterbox()
	lb.show_bars(0.11, 0.4)
	if intro_cam != null and intro_cam.has_method("set_priority"):
		intro_cam.set(&"priority", 50)

	# Trời đất tối sầm lại + mặt đất rung chuyển
	_dimmed_by_us = true
	ScreenFX.dim_world(0.56, 1.25)
	ScreenFX.rumble(6.2, 2.0)
	ScreenFX.shake(10.0)
	if barrier != null:
		barrier.seal(true)
	await get_tree().create_timer(1.45).timeout
	if not is_inside_tree():
		return

	# Mộc Hươu hiện ra trong luồng sáng lục bảo giữa đỉnh núi
	ScreenFX.flash(0.68, 0.50, Color(0.45, 1.0, 0.72))
	ScreenFX.shake(12.0)
	_spawn_boss(player, false)
	await get_tree().create_timer(1.45).timeout
	if not is_inside_tree():
		return

	# Chuyển sang sắc trời u ám nhẹ để thấy rõ trận chiến và nhả điều khiển
	ScreenFX.dim_world(0.32, 0.65)
	if intro_cam != null and intro_cam.has_method("set_priority"):
		intro_cam.set(&"priority", 0)
	await lb.hide_bars(0.35)
	CutsceneDirector.show_hud(self)
	CutsceneDirector.unprotect_player(self)
	if is_instance_valid(player) and player.has_method("set_controls_enabled"):
		player.set_controls_enabled(true)
	_activate_boss(player)


func _play_short_reengage(player: Node3D) -> void:
	# Cảnh trời tối rút gọn (~1.8 s) cho lần quay lại sau khi hồi sinh tại Miếu
	if player.has_method("set_controls_enabled"):
		player.set_controls_enabled(false)
	_dimmed_by_us = true
	ScreenFX.dim_world(0.48, 0.75)
	ScreenFX.rumble(5.0, 1.1)
	ScreenFX.shake(8.5)
	if barrier != null:
		barrier.seal(true)
	await get_tree().create_timer(0.95).timeout
	if not is_inside_tree():
		return

	ScreenFX.flash(0.50, 0.35, Color(0.45, 1.0, 0.72))
	_spawn_boss(player, false)
	await get_tree().create_timer(0.65).timeout
	if not is_inside_tree():
		return

	ScreenFX.dim_world(0.32, 0.45)
	if is_instance_valid(player) and player.has_method("set_controls_enabled"):
		player.set_controls_enabled(true)
	_activate_boss(player)


func _spawn_boss(player: Node3D, alert_immediately: bool) -> void:
	var spawn_pos: Vector3 = boss_spawn_point.global_position if boss_spawn_point != null else global_position
	var stag := wood_stag_scene.instantiate() as EnemyCharacter
	if stag == null:
		return
	add_child(stag)
	stag.global_position = spawn_pos
	stag.home_position = spawn_pos
	stag.set(&"ai_paused", not alert_immediately)
	_boss = stag

	# Hiệu ứng hiện hình dần từ ánh sáng rừng (ưu tiên dissolve_amount của ShaderMaterial)
	var spr := stag.get_node_or_null("Sprite3D") as Sprite3D
	if spr != null:
		var smat := spr.material_override as ShaderMaterial
		if smat != null:
			smat.set_shader_parameter(&"dissolve_edge_color", Color(0.42, 1.0, 0.68, 1.0))
			smat.set_shader_parameter(&"dissolve_amount", 1.0)
			var tw := create_tween()
			tw.tween_method(
				func(v: float) -> void:
					if is_instance_valid(smat):
						smat.set_shader_parameter(&"dissolve_amount", v),
				1.0, 0.0, 0.75
			).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		else:
			spr.modulate = Color(0.6, 1.0, 0.8, 0.0)
			var tw := create_tween()
			tw.tween_property(spr, "modulate", Color(1.0, 1.0, 1.0, 1.0), 0.75).set_trans(Tween.TRANS_SINE)

	if alert_immediately:
		_activate_boss(player)


func _activate_boss(player: Node3D) -> void:
	if _boss == null or not is_instance_valid(_boss):
		return
	_boss.set(&"ai_paused", false)
	if player != null and is_instance_valid(player):
		_boss.alert(player)


func _on_entity_died(entity: Node, _killer: Node) -> void:
	if _boss == null or entity != _boss:
		return
	_handle_boss_defeated()


func _handle_boss_defeated() -> void:
	WorldState.set_flag(defeat_flag, true)
	ScreenFX.flash(0.75, 0.70, Color(0.64, 1.0, 0.82))
	ScreenFX.shake(7.5)

	# Mộc Hươu phát sáng tan dần vào rừng, trời quang đãng trở lại, lối ra mở
	await get_tree().create_timer(0.6).timeout
	if not is_inside_tree():
		return
	_dimmed_by_us = false
	ScreenFX.undim(1.6)
	if barrier != null:
		barrier.unseal(true)
	EventBus.toast_requested.emit(
		null,
		"Mộc Hươu đã lắng dịu!",
		"Linh thú đã tan trở về rừng sâu. Hãy quay lại Mộc Thành báo cáo với Chủ thành.",
		"normal"
	)


func _get_letterbox() -> Letterbox:
	var lb := CutsceneDirector.get_node_or_null("Letterbox") as Letterbox
	if lb == null:
		lb = Letterbox.new()
		lb.name = "Letterbox"
		CutsceneDirector.add_child(lb)
	return lb
