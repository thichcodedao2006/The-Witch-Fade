class_name MocShrineRitualController
extends Node3D

## Điều phối toàn bộ khu Miếu thờ trên cụm núi giữa (MQ-MOC-06C & MQ-MOC-07):
## 1. Ẩn Người giữ lễ tại Miếu & khóa trụ Checkpoint cạnh Miếu cho đến khi bật cờ "moc.keeper.at_shrine".
## 2. Khi xong MQ-MOC-06C (cờ "moc.shrine.offerings_placed"): hiện lễ vật trên Đài tế đàn + hào quang nhẹ quanh Người giữ lễ.
## 3. Khi MQ-MOC-07 đang mở: bật tương tác Đài tế đàn → tiêu thụ Nước Thần, kích hoạt Checkpoint Miếu,
##    chạy cutscene nghi lễ → hoàn thành MQ-MOC-07 → tự mở MQ-MOC-08.
##
## Cutscene nghi lễ (CinematicCamera, Letterbox):
##   1. Toàn cảnh: máy cẩu hạ dần từ trên cao xuống Miếu trong lúc Người chơi & Người giữ lễ vào vị trí.
##   2. Khấn vái: góc thấp cạnh Người giữ lễ, máy đẩy chậm vào; Đài tế đàn sáng rune, đất rung khẽ.
##   3. Cao trào: máy bay vòng cung quanh Đài tế đàn, lốc lá xoáy quanh Miếu, trời tối dần, rung đất dữ dội.
##   4. Im bặt: cắt cảnh sang góc rộng tĩnh, trời sáng lại, một nhịp lặng → thoại phần 1 (nghi lễ như thất bại).
##   5. Xoay camera theo vòng cung ra sau lưng hai người đang nhìn về hướng đỉnh núi cao nhất, rồi cẩu máy
##      vượt lên vách đá phía Tây Miếu (đỉnh núi hiện ra phía xa) và zoom tele:
##      linh khí xoáy + sấm sét trên đỉnh núi → thoại phần 2.
##   6. Máy vòng về Miếu → thoại phần 3 (chỉ đường) → Người giữ lễ về chỗ canh, trả camera.

@export var shrine: MocShrine
@export var keeper_npc: NPCCharacter
@export var shrine_checkpoint: RestPoint
## Góc máy kết thúc cú cẩu toàn cảnh (để trống = dùng cam_establish_to tính từ Đài tế đàn).
@export var ritual_focus_cam: Node3D
@export var ritual_aura_light: OmniLight3D

@export_group("Cờ WorldState")
@export var keeper_at_shrine_flag: String = "moc.keeper.at_shrine"
@export var offerings_placed_flag: String = "moc.shrine.offerings_placed"
@export var altar_started_flag: String = "moc.ritual.altar_started"
@export var cutscene_finished_flag: String = "moc.ritual.cutscene_finished"
@export var ritual_done_flag: String = "moc.ritual.done"

@export_group("Thoại cutscene")
## Phần 1: sau khi mặt đất im bặt (nghi lễ như thất bại).
@export var aftermath_timeline: String = "ritual_keeper_07_aftermath"
## Phần 2: trong lúc camera nhìn về đỉnh núi.
@export var summit_timeline: String = "ritual_keeper_07_summit"
## Phần 3: camera quay về Miếu, Người giữ lễ chỉ đường.
@export var send_off_timeline: String = "ritual_keeper_07_send_off"

@export_group("Đỉnh núi (hướng camera xoay tới)")
## Điểm trên đỉnh núi cao nhất (vd. MQ_MOC_08/BossSpawnPoint). Để trống = dùng summit_fallback_position.
@export var summit_marker: Node3D
@export var summit_fallback_position := Vector3(54.0, 33.0, 66.0)
## Kích thước lốc linh khí trên đỉnh núi (pixel_size của VFX) — nhìn từ xa ~100 m nên cần to.
@export var summit_vortex_pixel_size := 0.0625
@export var summit_light_color := Color(0.5, 1.0, 0.7)

@export_group("Góc máy (tính từ tâm Đài tế đàn)")
@export var cam_fov := 30.0
@export var cam_establish_from := Vector3(0.0, 13.0, 27.0)
@export var cam_establish_to := Vector3(0.0, 7.9, 20.4)
@export var cam_establish_time := 3.4
@export var cam_prayer_from := Vector3(-6.8, 2.4, 8.2)
@export var cam_prayer_to := Vector3(-5.0, 2.1, 6.2)
@export var cam_prayer_fov := 26.0
@export var cam_orbit_radius := 11.5
@export var cam_orbit_height := 5.2
@export var cam_orbit_from_deg := 132.0
@export var cam_orbit_to_deg := 48.0
@export var cam_silence := Vector3(7.5, 7.5, 17.5)
@export var cam_two_shot := Vector3(1.2, 4.0, 10.0)
## Góc sau lưng hai nhân vật (lùi / cao / lệch ngang, m) khi cả hai quay về hướng đỉnh núi:
## nhìn chếch xuống qua vai họ về phía vách đá phía Tây Miếu.
@export var summit_cam_back := 6.0
@export var summit_cam_height := 4.2
@export var summit_cam_side := 0.0
## Vách đá phía Tây Miếu che đỉnh núi ở tầm mắt → cẩu máy lên cao vượt vách (lùi / cao so với hai người)
## để đỉnh núi hiện ra phía xa, rồi zoom tele. Mặt đỉnh núi cao hơn Miếu ~13 m: máy phải lên cao hơn mặt
## đỉnh thì mới thấy được cao nguyên nơi lốc lá xoáy & sét giáng (11 m: tia nhìn bị mép cao nguyên chặn).
@export var summit_crane_back := 3.0
@export var summit_crane_height := 24.0
## Điểm nhìn khi cẩu máy: cao hơn mặt đỉnh núi bấy nhiêu mét (thấp = thấy rõ mặt đất dưới chân lốc lá).
@export var summit_look_height := 5.0
@export var summit_fov := 16.0

@export_group("Âm thanh (id SoundCue, để trống = im)")
## Đất rung dữ dội lúc cao trào (tắt phụt khi im bặt).
@export var quake_cue: StringName = &"cs_ground_tearing"
## Lốc lá xoáy quanh Miếu lúc cao trào (tắt phụt khi im bặt).
@export var swirl_cue: StringName = &"cs_leaf_swirl"
## Sấm trên đỉnh núi, nghe từ Miếu cách ~100 m.
@export var thunder_cue: StringName = &"thunder_far"
## Nhạc nền suốt cutscene nghi lễ (đè lên nhạc khu, trả lại khi xong). Để trống = giữ nhạc khu.
@export var ritual_music: AudioStream = preload("res://assets/audio/final boss/Cutscene/ritual_background.mp3")
@export_range(-40.0, 12.0) var ritual_music_db := 0.0

const RITUAL_MUSIC_KEY := &"moc_ritual"

var _running_ritual: bool = false
var _keeper_home: Vector3 = Vector3.ZERO
var _omen_nodes: Array[Node] = []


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
	_set_player_controls(player, false)
	CutsceneDirector.hold_world(self)
	CutsceneDirector.protect_player(self)
	CutsceneDirector.hide_hud(self)
	CinematicCamera.set_gameplay_hud_hidden(self, true)
	EventBus.interact_prompt_hidden.emit()

	var lb := _get_letterbox()
	lb.show_bars(0.12, 0.6)
	if ritual_music != null:
		AudioManager.push_music(RITUAL_MUSIC_KEY, ritual_music, ritual_music_db, 1.5)

	var altar := _altar_position()
	var world := get_tree().current_scene
	var cam := CinematicCamera.create(self, cam_fov)

	# ---- 1. Toàn cảnh: máy cẩu hạ dần xuống Miếu, hai người bước vào vị trí nghi lễ ----
	var est_end_pos := altar + cam_establish_to
	var est_end_look := altar + Vector3.UP * 0.8
	if ritual_focus_cam != null:
		est_end_pos = ritual_focus_cam.global_position
		est_end_look = est_end_pos - ritual_focus_cam.global_basis.z * 20.0
	await cam.begin(altar + cam_establish_from, altar + Vector3.UP * 0.5, 1.1)
	if not _alive():
		return
	cam.move_to(est_end_pos, est_end_look, cam_establish_time)
	await _move_actors_to_stand_points(player)
	if not _alive():
		return
	await _wait(maxf(cam_establish_time - 0.75, 0.4))
	if not _alive():
		return

	# ---- 2. Khấn vái: góc thấp cạnh Người giữ lễ, máy đẩy chậm vào, rune tế đàn bừng sáng ----
	if keeper_npc != null:
		keeper_npc.face_direction(altar - keeper_npc.global_position, true)
		keeper_npc.play("pray")
	if shrine != null:
		shrine.start_ritual(false)
	var keeper_head := (keeper_npc.global_position if keeper_npc != null else altar) + Vector3.UP * 1.4
	cam.cut(altar + cam_prayer_from, keeper_head, cam_prayer_fov)
	cam.move_to(altar + cam_prayer_to, keeper_head + Vector3.UP * 0.1, 2.6)
	ScreenFX.rumble(1.2, 2.4)
	CinematicFx.light_pulse(world, altar + Vector3.UP * 1.2, Color(0.55, 1.0, 0.74), 2.5, 10.0, 1.8, 0.8)
	await _wait(2.4)
	if not _alive():
		return

	# ---- 3. Cao trào: máy bay vòng quanh Đài tế đàn, lốc lá xoáy quanh Miếu, trời tối, đất rung dữ dội ----
	if keeper_npc != null:
		keeper_npc.play("ritual")
	cam.zoom_to(cam_fov, 0.6)
	cam.orbit(altar, cam_orbit_radius, cam_orbit_height, cam_orbit_from_deg, cam_orbit_to_deg, 3.5,
		Vector3.UP * 1.4)
	ScreenFX.flash(0.45, 0.55, Color(0.55, 1.0, 0.74))
	ScreenFX.dim_world(0.3, 0.9)
	ScreenFX.rumble(3.5, 1.2)
	ScreenFX.shake(6.0)
	_play_cue(quake_cue, altar)
	_play_cue(swirl_cue, altar)
	var swirl := StagFx.spawn(world, "ART-PETALSTORM", 0, altar, CinematicFx.STAG_PX * 1.4, false, 3.3)
	_track_omen(swirl)
	CinematicFx.light_pulse(world, altar + Vector3.UP * 2.0, Color(0.55, 1.0, 0.74), 4.5, 18.0, 2.6, 0.6)
	await _wait(1.2)
	if not _alive():
		return
	ScreenFX.shake(8.5)
	ScreenFX.rumble(5.0, 1.15)
	await _wait(1.15)
	if not _alive():
		return
	ScreenFX.shake(11.0)
	ScreenFX.rumble(6.5, 1.1)
	await _wait(1.1)
	if not _alive():
		return

	# ---- 4. Im bặt: cắt sang góc rộng tĩnh, trời sáng lại, một nhịp lặng ----
	AudioManager.stop_sound(quake_cue, 0.12)
	AudioManager.stop_sound(swirl_cue, 0.12)
	if shrine != null:
		shrine.stop_ritual(true, false)
	cam.cut(altar + cam_silence, altar + Vector3(-0.5, 1.0, 0.0), cam_fov)
	ScreenFX.undim(0.9)
	if keeper_npc != null:
		keeper_npc.play("idle")
	await _wait(1.1)
	if not _alive():
		return
	ScreenFX.shake(1.5)                                   # dư chấn cuối cùng rồi tắt hẳn
	await _wait(0.9)
	if not _alive():
		return

	# ---- Thoại phần 1: nghi lễ như thất bại ----
	var mid := _actors_midpoint(player, altar)
	if keeper_npc != null and player != null:
		keeper_npc.face_direction(player.global_position - keeper_npc.global_position, true)
	await cam.move_to(altar + cam_two_shot, mid + Vector3.UP * 1.3, 1.3)
	if not _alive():
		return
	await _play_dialog(aftermath_timeline, player)
	if not _alive():
		return

	# ---- 5. Xoay camera ra sau lưng hai người, hướng về đỉnh núi cao nhất ----
	var summit := _summit_position()
	var to_summit := summit - mid
	to_summit.y = 0.0
	to_summit = to_summit.normalized() if to_summit.length_squared() > 0.01 else Vector3.LEFT
	var side := to_summit.cross(Vector3.UP).normalized()
	var summit_cam_pos := mid - to_summit * summit_cam_back + side * summit_cam_side + Vector3.UP * summit_cam_height
	var behind_look := mid + to_summit * 6.0 + Vector3.UP * 2.2   # hai người ở 1/3 dưới khung, vách đá phía trước
	var crane_pos := mid - to_summit * summit_crane_back + Vector3.UP * summit_crane_height
	var summit_look := summit + Vector3.UP * summit_look_height
	if keeper_npc != null:
		keeper_npc.face_direction(summit - keeper_npc.global_position, true)
	if player is BaseCharacter:
		(player as BaseCharacter).change_direction(CinematicFx.direction_towards(player.global_position, summit))
	_spawn_summit_omen(world, summit)
	ScreenFX.rumble(1.0, 2.8)
	await cam.arc_to(mid, summit_cam_pos, behind_look, 2.4)
	if not _alive():
		return
	await _wait(0.45)
	if not _alive():
		return
	# Cẩu máy vượt lên vách đá: hai người khuất dần dưới khung, đỉnh núi cuộn linh khí hiện ra phía xa
	await cam.move_to(crane_pos, summit_look, 2.6)
	if not _alive():
		return
	cam.zoom_to(summit_fov, 2.0)
	await _wait(0.5)
	if not _alive():
		return
	# Sét giáng thật xuống mặt đất đỉnh núi (on_top = false: đồi / cây phía trước che được như vật thật)
	CinematicFx.lightning(world, summit + Vector3(2.5, 0.0, -1.5), null, 2.2, 0.7, Color(0.9, 1.0, 0.92), thunder_cue,
		false)
	await _wait(1.1)
	if not _alive():
		return
	CinematicFx.lightning(world, summit + Vector3(-3.0, 0.0, 2.0), null, 2.6, 0.85, Color(0.9, 1.0, 0.92), thunder_cue,
		false)
	await _wait(0.6)
	if not _alive():
		return
	await _play_dialog(summit_timeline, player)
	if not _alive():
		return

	# ---- 6. Máy vòng về Miếu, Người giữ lễ chỉ đường ----
	_fade_omen(1.6)
	cam.zoom_to(cam_fov, 1.6)
	mid = _actors_midpoint(player, altar)
	if keeper_npc != null and player != null:
		keeper_npc.face_direction(player.global_position - keeper_npc.global_position, true)
	if player is BaseCharacter and keeper_npc != null:
		(player as BaseCharacter).change_direction(CinematicFx.direction_towards(player.global_position, keeper_npc.global_position))
	await cam.arc_to(mid, altar + cam_two_shot, mid + Vector3.UP * 1.3, 2.2)
	if not _alive():
		return
	await _play_dialog(send_off_timeline, player)
	if not _alive():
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
	lb.hide_bars(0.6)
	# Chuyển thẳng sang nhạc căng thẳng của đỉnh núi (SummitWoodStagController), không quay về nhạc khu.
	# Đẩy nhạc mới lên trước rồi mới gỡ nhạc nghi lễ → chỉ crossfade 1 lần.
	get_tree().call_group(&"moc_summit_controller", &"start_tension_audio", 2.0)
	AudioManager.pop_music(RITUAL_MUSIC_KEY, 2.0)
	await cam.end()
	CutsceneDirector.show_hud(self)
	if not CutsceneDirector.is_hud_hidden():
		CinematicCamera.set_gameplay_hud_hidden(self, false)
	CutsceneDirector.unprotect_player(self)
	CutsceneDirector.release_world(self)
	_set_player_controls(player, true)

	_running_ritual = false
	WorldState.set_flag(cutscene_finished_flag, true)
	_sync_shrine_state()


## Người chơi & Người giữ lễ bước vào đúng vị trí đứng nghi lễ trên Đài tế đàn.
func _move_actors_to_stand_points(player: Node3D) -> void:
	var move_tw := create_tween().set_parallel(true)
	var moved := false
	if player != null and shrine != null and shrine.player_stand_point != null:
		move_tw.tween_property(player, "global_position", shrine.player_stand_point.global_position, 0.75) \
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		moved = true
	if keeper_npc != null and shrine != null and shrine.keeper_stand_point != null:
		keeper_npc.face_direction(shrine.keeper_stand_point.global_position - keeper_npc.global_position, true)
		keeper_npc.play("walk")
		move_tw.tween_property(keeper_npc, "global_position", shrine.keeper_stand_point.global_position, 0.75) \
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		moved = true
	if not moved:
		move_tw.kill()
		return
	await move_tw.finished
	if keeper_npc != null and is_instance_valid(keeper_npc):
		keeper_npc.play("idle")


## Lốc linh khí + đèn xanh lục bảo trên đỉnh núi (thấy được từ Miếu cách ~100 m).
## Lốc đứng thật trên mặt đất đỉnh núi (có depth test): góc máy sau lưng bị vách đá che là đúng,
## cẩu máy vượt vách mới thấy lốc xoáy trên cao nguyên.
func _spawn_summit_omen(world: Node, summit: Vector3) -> void:
	var vortex := StagFx.spawn(world, "ART-PETALSTORM", 0, summit, summit_vortex_pixel_size)
	if vortex:
		vortex.modulate = Color(1.0, 1.0, 1.0, 0.0)
		vortex.create_tween().tween_property(vortex, "modulate:a", 1.0, 1.2)
		_track_omen(vortex)
	var glow := OmniLight3D.new()
	glow.light_color = summit_light_color
	glow.omni_range = 46.0
	glow.light_energy = 0.0
	glow.shadow_enabled = false
	world.add_child(glow)
	glow.global_position = summit + Vector3.UP * 12.0
	glow.create_tween().tween_property(glow, "light_energy", 6.0, 1.6).set_trans(Tween.TRANS_SINE)
	_track_omen(glow)


func _track_omen(n: Node) -> void:
	if n != null:
		_omen_nodes.append(n)


func _fade_omen(time: float) -> void:
	for n in _omen_nodes:
		if not is_instance_valid(n):
			continue
		if n is OmniLight3D:
			var tw := n.create_tween()
			tw.tween_property(n, "light_energy", 0.0, time)
			tw.tween_callback(n.queue_free)
		elif n is Node3D:
			StagFx.fade_out(n as Node3D, time, time)
	_omen_nodes.clear()


func _exit_tree() -> void:
	_fade_omen(0.01)
	if _running_ritual:
		AudioManager.pop_music(RITUAL_MUSIC_KEY, 0.5)   # nạp lại scene giữa cutscene: trả nhạc khu


## Chạy một timeline và chờ đúng timeline đó kết thúc; DialogManager mở lại điều khiển khi hết thoại
## nên khóa lại ngay (cutscene vẫn đang chạy).
func _play_dialog(timeline: String, player: Node3D) -> void:
	if timeline == "":
		return
	if keeper_npc != null:
		DialogManager.speaker_npc = keeper_npc
	DialogManager.start(timeline)
	while DialogManager.is_running():
		var finished: String = await DialogManager.dialog_ended
		if finished == timeline or "/" + timeline + "." in finished:
			break
	_set_player_controls(player, false)


func _set_player_controls(player: Node3D, on: bool) -> void:
	if player != null and is_instance_valid(player) and player.has_method("set_controls_enabled"):
		player.set_controls_enabled(on)


func _altar_position() -> Vector3:
	if shrine != null:
		if shrine.altar_center != null:
			return shrine.altar_center.global_position
		return shrine.global_position + Vector3.UP * 1.5
	return global_position


func _summit_position() -> Vector3:
	return summit_marker.global_position if summit_marker != null else summit_fallback_position


func _actors_midpoint(player: Node3D, fallback: Vector3) -> Vector3:
	var pts: Array[Vector3] = []
	if player != null and is_instance_valid(player):
		pts.append(player.global_position)
	if keeper_npc != null and is_instance_valid(keeper_npc):
		pts.append(keeper_npc.global_position)
	if pts.is_empty():
		return fallback
	var sum := Vector3.ZERO
	for p in pts:
		sum += p
	return sum / float(pts.size())


func _play_cue(cue: StringName, pos: Vector3) -> void:
	if cue != &"":
		AudioManager.play_at(cue, pos)


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout


func _alive() -> bool:
	return is_inside_tree()


func _get_letterbox() -> Letterbox:
	var lb := CutsceneDirector.get_node_or_null("Letterbox") as Letterbox
	if lb == null:
		lb = Letterbox.new()
		lb.name = "Letterbox"
		CutsceneDirector.add_child(lb)
	return lb
