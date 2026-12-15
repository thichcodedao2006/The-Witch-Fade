class_name MocShrineRitualController
extends Node3D

## Điều phối toàn bộ khu Miếu thờ trên cụm núi giữa (MQ-MOC-06C & MQ-MOC-07):
## 1. Ẩn Người giữ lễ tại Miếu & khóa trụ Checkpoint cạnh Miếu cho đến khi bật cờ "moc.keeper.at_shrine".
## 2. Khi xong MQ-MOC-06C (cờ "moc.shrine.offerings_placed"): hiện lễ vật trên Đài tế đàn + hào quang nhẹ quanh Người giữ lễ.
## 3. Khi MQ-MOC-07 đang mở: bật tương tác Đài tế đàn → tiêu thụ Nước Thần, kích hoạt Checkpoint Miếu,
##    chạy cutscene nghi lễ (Letterbox + góc máy tế đàn + anim pray/ritual + sáng rune & lá bay + rung đất dữ dội
##    rồi im bặt + đối thoại ritual_keeper_07_aftermath chỉ lên đỉnh núi) → hoàn thành MQ-MOC-07 → tự mở MQ-MOC-08!

@export var shrine: MocShrine
@export var keeper_npc: NPCCharacter
@export var shrine_checkpoint: RestPoint
@export var ritual_focus_cam: Node3D
@export var ritual_aura_light: OmniLight3D

@export_group("Cờ WorldState")
@export var keeper_at_shrine_flag: String = "moc.keeper.at_shrine"
@export var offerings_placed_flag: String = "moc.shrine.offerings_placed"
@export var altar_started_flag: String = "moc.ritual.altar_started"
@export var cutscene_finished_flag: String = "moc.ritual.cutscene_finished"
@export var ritual_done_flag: String = "moc.ritual.done"
@export var aftermath_timeline: String = "ritual_keeper_07_aftermath"

var _running_ritual: bool = false
var _keeper_home: Vector3 = Vector3.ZERO


func _ready() -> void:
	if shrine == null:
		push_warning("MocShrineRitualController: chưa gán node `shrine` (MocShrine) trong Inspector")
	if keeper_npc != null:
		_keeper_home = keeper_npc.global_position
	if shrine != null:
		shrine.offerings_flag = offerings_placed_flag
		if not shrine.shrine_interacted.is_connected(_on_shrine_interacted):
			shrine.shrine_interacted.connect(_on_shrine_interacted)
	if not EventBus.flag_changed.is_connected(_on_flag_changed):
		EventBus.flag_changed.connect(_on_flag_changed)

	call_deferred("_sync_shrine_state")


func _on_flag_changed(flag: String, _value: Variant) -> void:
	if flag in [
		keeper_at_shrine_flag,
		offerings_placed_flag,
		"quest.mq_moc_07.active",
		"quest.mq_moc_07.done",
		ritual_done_flag,
	]:
		call_deferred("_sync_shrine_state")


func _sync_shrine_state() -> void:
	var at_shrine: bool = WorldState.is_set(keeper_at_shrine_flag)
	var offerings_ready: bool = WorldState.is_set(offerings_placed_flag)
	var q07_active: bool = QuestManager.is_active(&"mq_moc_07")
	var ritual_done: bool = WorldState.is_set(ritual_done_flag)

	# 1. Người giữ lễ tại Miếu
	if keeper_npc != null and is_instance_valid(keeper_npc):
		keeper_npc.visible = at_shrine
		keeper_npc.set_physics_process(at_shrine)
		keeper_npc.set_process(at_shrine)
		var col := keeper_npc.get_node_or_null("CollisionShape3D") as CollisionShape3D
		if col != null:
			col.set_deferred("disabled", not at_shrine)
		if keeper_npc.interactable != null:
			keeper_npc.interactable.enabled = at_shrine and not _running_ritual
			if not at_shrine:
				keeper_npc.interactable.hide_interact()

	if ritual_aura_light != null:
		ritual_aura_light.visible = at_shrine and offerings_ready

	# 2. Trụ Checkpoint cạnh Miếu: chỉ hoạt động khi Người giữ lễ đã lên Miếu
	if shrine_checkpoint != null and is_instance_valid(shrine_checkpoint):
		_set_checkpoint_active(shrine_checkpoint, at_shrine)

	# 3. Trạng thái & tương tác Đài tế đàn
	if shrine != null and not _running_ritual:
		if offerings_ready or ritual_done:
			shrine.set_offerings_placed(true)
		else:
			shrine.set_state(MocShrine.State.ABANDONED, true)
		var can_start_ritual: bool = at_shrine and q07_active and not ritual_done
		shrine.set_interact_enabled(can_start_ritual, "Đặt Nước Thần & cử hành nghi lễ")


func _set_checkpoint_active(cp: RestPoint, active: bool) -> void:
	if cp.interactable != null:
		cp.interactable.enabled = active
		if not active:
			cp.interactable.hide_interact()
	var visuals := cp.get_node_or_null("Visuals") as Node3D
	if visuals != null:
		var crystal_light := visuals.get_node_or_null("CrystalLight") as OmniLight3D
		if crystal_light != null:
			crystal_light.visible = active
		var sparks := visuals.get_node_or_null("StarSparkles") as GPUParticles3D
		if sparks != null:
			sparks.emitting = active
			sparks.visible = active


func _on_shrine_interacted(by: Node3D) -> void:
	if _running_ritual:
		return
	if not QuestManager.is_active(&"mq_moc_07") or WorldState.is_set(ritual_done_flag):
		return
	_run_ritual_cutscene(by)


func _run_ritual_cutscene(player_node: Node3D) -> void:
	_running_ritual = true
	if shrine != null:
		shrine.set_interact_enabled(false)

	# Tiêu thụ Nước Thần khi đặt lên tế đàn (theo Quest_Design.md)
	var inv := ItemInventory.of_player(get_tree())
	if inv != null and inv.has(&"nuoc_than"):
		inv.remove(&"nuoc_than", 1)

	# Tự động đặt điểm hồi sinh tại Miếu để phòng người chơi quên bấm trụ Checkpoint trước khi lên đánh Boss
	if shrine_checkpoint != null:
		var rp := shrine_checkpoint.respawn_marker.global_position if shrine_checkpoint.respawn_marker != null else shrine_checkpoint.global_position
		GameManager.set_checkpoint(shrine_checkpoint.checkpoint_id, rp)

	WorldState.set_flag(altar_started_flag, true)

	# Khóa điều khiển & mở khung điện ảnh
	var player := player_node if player_node != null else get_tree().get_first_node_in_group(Constants.Groups.PLAYER) as Node3D
	if player != null and player.has_method("set_controls_enabled"):
		player.set_controls_enabled(false)
	CutsceneDirector.hold_world(self)
	CutsceneDirector.protect_player(self)
	CutsceneDirector.hide_hud(self)
	EventBus.interact_prompt_hidden.emit()

	var lb := _get_letterbox()
	lb.show_bars(0.11, 0.45)

	if ritual_focus_cam != null and ritual_focus_cam.has_method("set_priority"):
		ritual_focus_cam.set(&"priority", 50)

	# Đưa Người chơi & Người giữ lễ vào đúng vị trí đứng nghi lễ trên Đài tế đàn
	var move_tw := create_tween().set_parallel(true)
	if player != null and shrine != null and shrine.player_stand_point != null:
		move_tw.tween_property(player, "global_position", shrine.player_stand_point.global_position, 0.65) \
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	if keeper_npc != null and shrine != null and shrine.keeper_stand_point != null:
		keeper_npc.face_direction(shrine.keeper_stand_point.global_position - keeper_npc.global_position, true)
		keeper_npc.play("walk")
		move_tw.tween_property(keeper_npc, "global_position", shrine.keeper_stand_point.global_position, 0.75) \
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	await move_tw.finished
	if not is_inside_tree():
		return

	# Bước 1: Khấn vái + ánh sáng tế đàn bừng lên
	if keeper_npc != null and shrine != null:
		keeper_npc.face_direction(shrine.global_position - keeper_npc.global_position, true)
		keeper_npc.play("pray")
	if shrine != null:
		shrine.start_ritual(false)
	await get_tree().create_timer(1.35).timeout
	if not is_inside_tree():
		return

	# Bước 2: Múa nghi thức cổ + linh khí dâng cao + rung đất dữ dội
	if keeper_npc != null:
		keeper_npc.play("ritual")
	ScreenFX.flash(0.45, 0.55, Color(0.55, 1.0, 0.74))
	ScreenFX.dim_world(0.28, 0.85)
	ScreenFX.rumble(5.8, 2.2)
	ScreenFX.shake(8.5)
	await get_tree().create_timer(1.25).timeout
	if not is_inside_tree():
		return
	ScreenFX.shake(11.0)
	await get_tree().create_timer(1.15).timeout
	if not is_inside_tree():
		return

	# Bước 3: Bỗng im bặt — không có gì xuất hiện tại Miếu!
	if shrine != null:
		shrine.stop_ritual(true, false)
	await ScreenFX.undim(0.65)
	if keeper_npc != null:
		keeper_npc.play("idle")
	await get_tree().create_timer(0.85).timeout
	if not is_inside_tree():
		return

	# Bước 4: Người giữ lễ bối rối, cảm nhận linh khí trên đỉnh núi cao nhất & chỉ đường
	if keeper_npc != null and player != null:
		keeper_npc.face_direction(player.global_position - keeper_npc.global_position, true)
		DialogManager.speaker_npc = keeper_npc
	DialogManager.start(aftermath_timeline)
	await DialogManager.dialog_ended
	if not is_inside_tree():
		return

	# Đưa Người giữ lễ về đứng canh cạnh Miếu
	if keeper_npc != null and _keeper_home != Vector3.ZERO:
		keeper_npc.face_direction(_keeper_home - keeper_npc.global_position, true)
		keeper_npc.play("walk")
		var ret_tw := create_tween()
		ret_tw.tween_property(keeper_npc, "global_position", _keeper_home, 0.7).set_trans(Tween.TRANS_SINE)
		await ret_tw.finished
		if is_instance_valid(keeper_npc):
			keeper_npc.home_position = _keeper_home
			keeper_npc.change_direction("down_right")
			keeper_npc.play("idle")

	# Trả camera, HUD, điều khiển & hoàn thành MQ-MOC-07 (tự mở MQ-MOC-08)
	if ritual_focus_cam != null and ritual_focus_cam.has_method("set_priority"):
		ritual_focus_cam.set(&"priority", 0)
	await lb.hide_bars(0.4)
	CutsceneDirector.show_hud(self)
	CutsceneDirector.unprotect_player(self)
	CutsceneDirector.release_world(self)
	if player != null and player.has_method("set_controls_enabled"):
		player.set_controls_enabled(true)

	_running_ritual = false
	WorldState.set_flag(cutscene_finished_flag, true)
	_sync_shrine_state()


func _get_letterbox() -> Letterbox:
	var lb := CutsceneDirector.get_node_or_null("Letterbox") as Letterbox
	if lb == null:
		lb = Letterbox.new()
		lb.name = "Letterbox"
		CutsceneDirector.add_child(lb)
	return lb
