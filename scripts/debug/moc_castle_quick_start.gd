class_name MocCastleQuickStart
extends Node

## Node hỗ trợ test nhanh trên map Mộc (wood.tscn):
## Chỉ cần tích chọn `enabled = true` trong Inspector rồi chạy game (F6 hoặc New Game)
## để tự động bỏ qua toàn bộ chuỗi nhiệm vụ đầu (MQ-MOC-01 → MQ-MOC-05) và nhảy thẳng tới Mộc Thành
## (hoặc bất kỳ mốc nào trong chuỗi mới MQ-MOC-06 → MQ-MOC-08).
##
## An toàn tuyệt đối:
## - Chỉ chạy 1 lần lúc bắt đầu phiên test mới (WorldState còn trống): khi đi vào/ra Hang động
##   Người giữ lễ, hồi sinh ở Checkpoint hay tải file Save cũ sẽ KHÔNG ghi đè tiến độ.
## - Mặc định `debug_build_only = true` để tự vô hiệu hóa trong bản export release.

const APPLIED_FLAG := "debug.moc_skip.applied"

enum StartStage {
	## Cổng Mộc Thành — MQ-MOC-06 đang mở, có sẵn Thư giới thiệu để trình Lính canh và gặp Chủ thành.
	GATE_WITH_LETTER,
	## Sân trong Mộc Thành — Đã qua cổng, đứng ngay trước Chủ thành để xin phép vào Rừng Mộc Linh.
	AT_CITY_LORD,
	## Đã được Chủ thành cho phép — Mở sẵn MQ-MOC-06A, đứng ngay khe suối trước cửa hang Người giữ lễ.
	FOREST2_UNLOCKED_06A,
	## Tại Miếu núi giữa — Đã xong Hang & nguyên liệu, mở sẵn MQ-MOC-07 (cầm Nước Thần) để chạy nghi lễ.
	SHRINE_RITUAL_07,
	## Sau nghi lễ — Mở sẵn MQ-MOC-08, đứng chân dốc lên Đỉnh núi để test trận Boss Mộc Hươu.
	SUMMIT_BOSS_08,
}

@export_group("Bật / Tắt Test Nhanh")
## Tích chọn để bỏ qua các nhiệm vụ đầu và nhảy thẳng tới Mộc Thành (hoặc mốc đã chọn bên dưới).
@export var enabled: bool = false
## Mốc muốn nhảy thẳng tới khi bật `enabled`.
@export var start_stage: StartStage = StartStage.GATE_WITH_LETTER
## Tự dịch chuyển Player & snap Camera ngay tới vị trí của mốc đã chọn.
@export var teleport_player: bool = true
## Tặng sẵn trang bị/vàng/kinh nghiệm tương đương phần thưởng MQ-MOC-01 → MQ-MOC-05 để đánh thử thoải mái.
@export var grant_test_gear: bool = true
## Bỏ qua cutscene mở đầu và bảng hướng dẫn HUD đầu game.
@export var skip_tutorials: bool = true
## Chỉ chạy trong Editor / bản debug (tự tắt khi xuất bản release).
@export var debug_build_only: bool = true

var _applied_this_boot: bool = false


func _ready() -> void:
	if not enabled:
		return
	if debug_build_only and not (OS.has_feature("editor") or OS.is_debug_build()):
		return
	if WorldState.is_set(APPLIED_FLAG):
		return
	if GameManager.current_spawn_id != "" and GameManager.current_spawn_id != "Default":
		return
	# Không ghi đè nếu người chơi đang Load Save cũ (WorldState đã có tiến độ thật).
	# Bỏ qua cờ "cutscene.*": New Game từ Main Menu chiếu cutscene mở đầu (storybook_full)
	# và cutscene đó bật cờ "cutscene.storybook_full" TRƯỚC khi wood.tscn được nạp.
	if _has_real_progress():
		return

	_applied_this_boot = true
	_apply_world_flags_sync()
	call_deferred("_apply_post_ready")


## WorldState có cờ nào ngoài cờ "đã xem cutscene" không (có → đang chơi tiếp / load save).
func _has_real_progress() -> bool:
	for key in WorldState.to_dict().keys():
		if not String(key).begins_with("cutscene."):
			return true
	return false


## Đặt sẵn toàn bộ cờ WorldState đồng bộ ngay trước khi NPC / EnemyGroup / Cutscene / QuestPack chạy _ready().
func _apply_world_flags_sync() -> void:
	WorldState.set_flag(APPLIED_FLAG, true)
	WorldState.set_flag(GameManager.F_ENTITY_JOINED, true)
	if skip_tutorials:
		WorldState.set_flag("tutorial.hud_intro", true)
		WorldState.set_flag(BeeCombatTutorial.DONE_FLAG, true)

	# Đánh dấu hoàn thành ngược từ mốc cao xuống thấp để QuestManager._refresh()
	# không tự động kích hoạt các nhiệm vụ trung gian đã bỏ qua.
	if start_stage >= StartStage.SUMMIT_BOSS_08:
		WorldState.set_flag("quest.mq_moc_07.done", true)
		WorldState.set_flag("moc.ritual.altar_started", true)
		WorldState.set_flag("moc.ritual.cutscene_finished", true)
		WorldState.set_flag("moc.ritual.done", true)

	if start_stage >= StartStage.SHRINE_RITUAL_07:
		WorldState.set_flag("quest.mq_moc_06c.done", true)
		WorldState.set_flag("quest.mq_moc_06b.done", true)
		WorldState.set_flag("quest.mq_moc_06a.done", true)
		WorldState.set_flag("moc.cave.keeper_met", true)
		WorldState.set_flag("moc.cave.boars_trial_active", true)
		WorldState.set_flag("moc.cave.boars_killed", 5)
		WorldState.set_flag("moc.cave.door_opened", true)
		WorldState.set_flag("moc.sacred_water.obtained", true)
		WorldState.set_flag("moc.keeper.at_shrine", true)
		WorldState.set_flag("moc.shrine.offerings_placed", true)

	if start_stage >= StartStage.FOREST2_UNLOCKED_06A:
		WorldState.set_flag("quest.mq_moc_06.done", true)
		WorldState.set_flag("moc.castle.entered", true)
		WorldState.set_flag("moc.lord.servant_left", true)
		WorldState.set_flag("moc.forest2.unlocked", true)
	elif start_stage == StartStage.AT_CITY_LORD:
		WorldState.set_flag("moc.castle.entered", true)
		WorldState.set_flag("quest.mq_moc_06.obj.0", true)
		WorldState.set_flag("quest.mq_moc_06.obj.1", true)

	# Bỏ qua toàn bộ chuỗi nhiệm vụ ban đầu: MQ-MOC-05 → MQ-MOC-01
	WorldState.set_flag("quest.mq_moc_05.done", true)
	WorldState.set_flag("quest.mq_moc_05.obj.0", true)
	WorldState.set_flag("moc.letter.received", true)

	WorldState.set_flag("quest.mq_moc_04.done", true)
	WorldState.set_flag("moc.hive.entered", true)
	WorldState.set_flag("moc.miniboss.defeated", true)

	WorldState.set_flag("quest.mq_moc_03b.done", true)
	WorldState.set_flag("moc.prep.crafted", true)
	WorldState.set_flag("bee_preparation_complete", true)
	WorldState.set_flag("moc.hive.unlocked", true)

	WorldState.set_flag("quest.mq_moc_03a.done", true)
	WorldState.set_flag("moc.clue.village_info", 2)
	WorldState.set_flag("moc.khu1.t1_ambush_cleared", true)
	WorldState.set_flag("moc.khu1.t2_decoy_checked", true)
	WorldState.set_flag("moc.khu1.t2_rescued", true)
	WorldState.set_flag("moc.khu1.t2_rescue_cleared", true)
	WorldState.set_flag("moc.clues.t3", 2)
	WorldState.set_flag("moc.hive.found", true)
	WorldState.set_flag("bee_clues_complete", true)

	WorldState.set_flag("quest.mq_moc_02.done", true)
	WorldState.set_flag("moc.trust.trials_done", 2)
	WorldState.set_flag("village_trust_earned", true)

	WorldState.set_flag("quest.mq_moc_01.done", true)
	WorldState.set_flag("quest.mq_moc_01.obj.2", true)
	WorldState.set_flag("moc.gate.killed", 6)
	WorldState.set_flag("moc.gate.cleared", true)
	WorldState.set_flag("moc.village.killed", 10)
	WorldState.set_flag("moc.village.cleared", true)
	WorldState.set_flag("moc.village.siege_seen", true)
	WorldState.set_flag("moc.village.unlocked", true)


func _apply_post_ready() -> void:
	if not _applied_this_boot or not is_inside_tree():
		return

	var scene_root := get_parent()

	# Tắt cutscene mở đầu nếu đang bật trên scene
	if skip_tutorials and scene_root != null:
		var opening := scene_root.get_node_or_null("OpeningCutscene")
		if opening != null:
			opening.set(&"enabled", false)
			opening.queue_free()

	# Cấp vật phẩm nhiệm vụ & trang bị test
	var inv := ItemInventory.of_player(get_tree())
	if inv != null:
		if start_stage == StartStage.GATE_WITH_LETTER and not inv.has(&"thu_gioi_thieu"):
			inv.add(&"thu_gioi_thieu", 1)
		if start_stage == StartStage.SHRINE_RITUAL_07 and not inv.has(&"nuoc_than"):
			inv.add(&"nuoc_than", 1)
		if grant_test_gear:
			if not inv.has(&"nhan_doc_moc"):
				inv.add(&"nhan_doc_moc", 1)
			if not inv.has(&"gang_linh_moc"):
				inv.add(&"gang_linh_moc", 1)
			if inv.gold < 500:
				inv.add_gold(500 - inv.gold)

	var player := get_tree().get_first_node_in_group(Constants.Groups.PLAYER) as Node3D
	if grant_test_gear and player != null:
		var exp_comp := player.get_node_or_null("ExperienceComponent") as ExperienceComponent
		if exp_comp != null and exp_comp.get_level() < 3:
			exp_comp.add_xp(500)

	# Kích hoạt đúng nhiệm vụ của mốc test
	var target_quest: StringName = _get_stage_quest_id()
	if target_quest != &"" and not QuestManager.is_active(target_quest) and not QuestManager.is_done(target_quest):
		QuestManager.start(target_quest)
	if start_stage == StartStage.AT_CITY_LORD:
		# Bảo đảm 2 mục tiêu ngoài cổng đã đánh dấu xong để mục tiêu hiện tại là "Gặp Chủ thành"
		QuestManager.set_objective_flag(&"mq_moc_06", 0, true)
		QuestManager.set_objective_flag(&"mq_moc_06", 1, true)

	print("[DevSkipToMocCastle] Đã bỏ qua MQ-MOC-01..05 → Mốc: %s | Quest: %s" % [
		StartStage.keys()[start_stage],
		String(target_quest),
	])

	if teleport_player and start_stage >= StartStage.FOREST2_UNLOCKED_06A:
		await _enter_forest()
		return

	# Dịch chuyển Player + snap Camera & Companion tới vị trí mốc test
	if teleport_player and player != null:
		await get_tree().physics_frame
		if not is_inside_tree() or not is_instance_valid(player):
			return
		var target_pos := _snap_ground(_get_stage_spawn_pos())
		_teleport_and_snap(scene_root, player, target_pos)

		# Nếu vào qua New Game (GameManager.start_game đang làm nóng shader), giữ nguyên vị trí sau khi xong
		if GameManager.is_changing_area():
			while GameManager.is_changing_area() and is_inside_tree():
				await get_tree().process_frame
			if is_inside_tree() and is_instance_valid(player):
				_teleport_and_snap(scene_root, player, target_pos)


## Các mốc từ 06A trở đi nằm ở Rừng Mộc Linh, scene riêng: đổi khu (mang theo đồ test) rồi đứng vào đúng chỗ.
func _enter_forest() -> void:
	# Vào qua New Game thì GameManager còn đang nạp map chính, gọi change_area lúc này sẽ bị bỏ qua.
	await get_tree().process_frame
	while GameManager.is_changing_area():
		await get_tree().process_frame
		if not is_inside_tree():
			return
	if start_stage >= StartStage.SHRINE_RITUAL_07:
		GameManager.set_checkpoint("moc_shrine", Vector3(139.2, 19.0, 30.2))
		WorldState.set_flag(GameManager.F_CP_AREA, MocLinhRegion.SCENE)
	# Không await: node này bị giải phóng cùng map chính giữa lúc đổi khu.
	GameManager.change_area(MocLinhRegion.SCENE, "Default", { "position": _get_stage_spawn_pos() })


func _teleport_and_snap(scene_root: Node, player: Node3D, pos: Vector3) -> void:
	player.global_position = pos
	if player.has_method("reset_physics_interpolation"):
		player.reset_physics_interpolation()
	if "_last_safe_pos" in player:
		player.set(&"_last_safe_pos", pos)
	GameManager._record_arrival(pos)
	GameManager._ensure_companion(scene_root)
	GameManager._snap_companion_to_player(scene_root, player)
	GameManager._snap_camera_to_player(scene_root, player)


func _snap_ground(fallback: Vector3) -> Vector3:
	var root_3d := get_parent() as Node3D
	if root_3d == null or not root_3d.is_inside_tree():
		return fallback
	var space := root_3d.get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(
		Vector3(fallback.x, fallback.y + 18.0, fallback.z),
		Vector3(fallback.x, fallback.y - 18.0, fallback.z)
	)
	q.collision_mask = 1
	var hit: Dictionary = space.intersect_ray(q)
	if not hit.is_empty():
		var hp: Vector3 = hit["position"]
		return Vector3(fallback.x, hp.y + 0.05, fallback.z)
	return fallback


func _get_stage_quest_id() -> StringName:
	match start_stage:
		StartStage.GATE_WITH_LETTER, StartStage.AT_CITY_LORD:
			return &"mq_moc_06"
		StartStage.FOREST2_UNLOCKED_06A:
			return &"mq_moc_06a"
		StartStage.SHRINE_RITUAL_07:
			return &"mq_moc_07"
		StartStage.SUMMIT_BOSS_08:
			return &"mq_moc_08"
	return &""


func _get_stage_spawn_pos() -> Vector3:
	match start_stage:
		StartStage.GATE_WITH_LETTER:
			return Vector3(218.5, 3.1, 120.2)
		StartStage.AT_CITY_LORD:
			return Vector3(275.5, 3.1, 120.0)
		StartStage.FOREST2_UNLOCKED_06A:
			return Vector3(284.0, 1.0, 52.0)
		StartStage.SHRINE_RITUAL_07:
			return Vector3(148.0, 19.0, 31.5)
		StartStage.SUMMIT_BOSS_08:
			return Vector3(84.0, 23.0, 66.0)
	return Vector3(218.5, 3.1, 120.2)
