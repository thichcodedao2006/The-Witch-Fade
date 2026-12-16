class_name SummitWoodStagController
extends Node3D

## Điều phối sự kiện đỉnh núi cao nhất & trận Boss cuối Mộc Hươu (MQ-MOC-08) mà KHÔNG sửa wood_stag.gd:
## - Trước khi xong nghi lễ MQ-MOC-07 (moc.ritual.done) hoặc sau khi đã thắng (moc.summit.stag_defeated):
##   đỉnh núi trống yên bình, Mộc Hươu không xuất hiện, rào rễ cây mở.
## - Lần đầu bước lên đỉnh sau MQ-MOC-07 (bật moc.summit.reached + moc.summit.intro_seen) — cutscene:
##     1. Máy đứng yên phía camera gameplay, xoay theo người chơi bước vào cao nguyên trống → thoại "yên ắng quá".
##     2. Bất ngờ mặt đất rung lên, nứt toác, bụi bốc quanh chân.
##     3. Người chơi quay lại phía sau, máy xoay theo (vẫn đứng yên): rễ cây (BossArenaBarrier) trồi lên chặn lối xuống.
##     4. Trời đất tối sầm (StagStormSky + dim), lùi máy ra toàn cảnh, sấm sét giáng quanh đỉnh núi.
##     5. Từng mảnh gỗ nhỏ bay tới ghép thành hình Mộc Hươu đang lơ lửng (WoodStagAssemblyFx).
##     6. Cận cảnh: hai mắt sáng rực lên.
##     7. Vỏ gỗ rung, nứt sáng rồi vỡ tung: rung màn, sóng xung kích, chớp sáng, một cơn gió thổi lá
##        bay vụt qua trước ống kính (WindGustLeaves) — Mộc Hươu thật hiện ra giữa luồng sáng.
##     8. Mộc Hươu hạ xuống đất, gầm lên (góc máy thấp) → thoại → vào trận.
## - Nếu người chơi gục ngã: GameManager hồi sinh tại trụ Checkpoint cạnh Miếu (nạp lại wood.tscn).
##   Khi quay lại đỉnh: bản rút gọn (~4 s, không thoại, giữ camera gameplay) — khóa rào, trời tối,
##   các mảnh gỗ ghép nhanh rồi vỡ, Mộc Hươu xuất hiện lại đầy máu.
## - Khi đánh bại Mộc Hươu: chớp sáng thanh tẩy, trời sáng trở lại, hàng rào rễ cây rút xuống mở lối,
##   bật moc.summit.stag_defeated (MQ-MOC-08 chuyển trạng thái sẵn sàng báo cáo Chủ thành).
##
## Mọi góc máy tính tương đối theo BossSpawnPoint / vị trí người chơi nên không cần node camera trong scene;
## intro_cam (nếu gán) chỉ dùng làm vị trí góc toàn cảnh lúc trời tối sầm.
## Người chơi và Mộc Hươu là sprite billboard vẽ cho góc nhìn gameplay (máy ở phía +Z nhìn về -Z): mọi góc máy
## giữ ở phía đó, đổi khung bằng cách xoay / zoom / lùi tiến máy, KHÔNG vòng máy ra sau lưng hay sang ngang
## nhân vật (sprite sẽ quay theo máy, giữ nguyên một khung hình → trông như ảnh dán).

@export var wood_stag_scene: PackedScene
@export var boss_spawn_point: Marker3D
@export var trigger_area: Area3D
@export var barrier: BossArenaBarrier
## (Tùy chọn) Góc máy toàn cảnh cũ. Chỉ dùng khi bật wide_from_intro_cam; mặc định dùng storm_wide_offset
## (góc thấp hơn, thấy được bầu trời bão và sét).
@export var intro_cam: Node3D
@export var wide_from_intro_cam := false

@export_group("Cờ WorldState")
@export var ritual_done_flag: String = "moc.ritual.done"
@export var summit_reached_flag: String = "moc.summit.reached"
@export var intro_seen_flag: String = "moc.summit.intro_seen"
@export var defeat_flag: String = "moc.summit.stag_defeated"

@export_group("Hội thoại")
## Lên tới đỉnh, trước khi mặt đất rung.
@export var arrive_timeline: String = "summit_08_arrive"
## Sau khi Mộc Hươu đáp xuống và gầm lên, ngay trước khi vào trận.
@export var awaken_timeline: String = "summit_08_awaken"

@export_group("Kịch bản")
## Người chơi tự bước tới điểm cách chỗ Mộc Hươu xuất hiện bấy nhiêu mét (theo hướng đi vào) để "kiểm tra".
@export var inspect_distance := 9.0
## Độ cao Mộc Hươu lơ lửng khi các mảnh gỗ ghép thành hình.
@export var float_height := 3.2
## Thời gian các mảnh gỗ bay tới ghép (lần đầu / lần quay lại).
@export var assemble_time := 3.6
@export var assemble_time_retry := 1.3
@export var spirit_color := Color(0.55, 1.0, 0.72)
@export var lightning_tint := Color(0.86, 0.95, 1.0)

@export_group("Trời tối sầm")
## Màu nắng / ánh sáng môi trường / sương khi bão kéo tới (xám lục u ám, khác bão tím GĐ3 của boss).
@export var storm_sun_tint := Color(0.42, 0.5, 0.56)
@export var storm_ambient_tint := Color(0.22, 0.27, 0.3)
@export var storm_mist_color := Color(0.17, 0.23, 0.21)
@export_range(0.0, 1.0, 0.01) var storm_dim := 0.5
## Độ tối giữ lại trong lúc đánh (để vẫn nhìn rõ đòn). Vỏ gỗ vỡ tung thì trời hửng dần về mức này.
@export_range(0.0, 1.0, 0.01) var fight_dim := 0.32
## Mộc Hươu sáng nổi hơn nền tối trong lúc hiện thân (dim_exempt của shader hit_flash, 0..1), về 0 khi vào trận.
@export_range(0.0, 1.0, 0.01) var reveal_glow := 0.55

@export_group("Máy quay")
@export_range(5.0, 90.0, 0.5) var cam_fov := 30.0
## Chỗ máy đứng suốt đoạn bước lên đỉnh → thoại → đất rung → quay lại nhìn rào rễ, tương đối điểm người chơi
## dừng chân (thế giới: +X phải màn hình, +Z phía camera gameplay). Máy đứng yên ở đây, chỉ xoay / zoom.
@export var vantage_offset := Vector3(3.0, 4.2, 13.0)
## Lúc bước vào: máy xoay bám theo điểm cao bấy nhiêu mét trên chân người chơi, nhìn trước theo hướng đi.
@export var walk_look_height := 1.2
@export var walk_look_lead := 1.5
## Thoại "yên ắng quá": nhìn xuống khoảng đất trống trước mặt người chơi bấy nhiêu mét để người chơi nằm
## nửa trên khung (không bị hộp thoại che), zoom chậm vào arrive_fov trong lúc thoại.
@export var arrive_look_ahead := 3.0
@export var arrive_look_height := 0.2
@export_range(5.0, 90.0, 0.5) var arrive_fov := 27.0
## Quay lại nhìn rào rễ: điểm nhìn giữa người chơi (0) và rào (1), zoom rộng ra turn_fov để thấy cả hai.
@export_range(0.0, 1.0, 0.01) var turn_look_blend := 0.5
@export var turn_look_height := 1.8
@export_range(5.0, 90.0, 0.5) var turn_fov := 45.0
@export var turn_pan_time := 0.9
## Toàn cảnh lúc trời tối (tương đối BossSpawnPoint) — chỉ dùng khi intro_cam trống.
@export var storm_wide_offset := Vector3(9.0, 5.5, 27.0)
## Trung cảnh chính diện lúc các mảnh gỗ ghép hình (bắt đầu → đẩy máy vào), tương đối BossSpawnPoint.
@export var form_cam_offset := Vector3(5.0, 5.2, 21.0)
@export var form_push_offset := Vector3(3.2, 5.8, 16.5)
## Cận cảnh hai mắt.
@export var eye_cam_distance := 7.2
@export_range(5.0, 90.0, 0.5) var eye_fov := 20.0
## Toàn cảnh lúc vỏ gỗ nứt & vỡ tung.
@export var burst_cam_offset := Vector3(4.0, 6.2, 25.0)
## Góc thấp hất lên khi Mộc Hươu đáp đất & gầm (đủ xa để thấy trọn gạc trên nền trời; cao hơn
## bụi hoa trang trí để tiền cảnh không bị che).
@export var hero_cam_offset := Vector3(4.0, 3.0, 19.0)
@export var hero_look_height := 5.0
@export_range(5.0, 90.0, 0.5) var hero_fov := 34.0
## Góc hai nhân vật cho thoại cuối (tương đối điểm giữa người chơi & Mộc Hươu): đủ xa để thấy trọn gạc
## mà người chơi vẫn nằm trên hộp thoại.
@export var two_shot_offset := Vector3(0.0, 8.5, 26.0)

@export_group("Âm thanh")
## Id cue trong SoundLibrary; để trống = im lặng.
## Mặt đất bất ngờ rung lên.
@export var quake_cue: StringName = &"stag_heavy_impact"
## Rễ cây trồi lên chặn lối (đè thêm lên tiếng MOC-04 của BossArenaBarrier), tắt dần sau barrier_sound_time giây.
@export var barrier_cue: StringName = &"cs_ground_tearing"
@export var barrier_sound_time := 1.4
@export var thunder_cue: StringName = &"thunder_close"
## Lốc lá quanh các mảnh gỗ đang ghép (tắt khi vỏ gỗ vỡ tung).
@export var assemble_cue: StringName = &"cs_leaf_swirl"
## Mảnh gỗ khớp vào thân (kêu cùng nhịp rung, mỗi 16 mảnh).
@export var piece_cue: StringName = &"stag_assemble_clack"
@export var burst_cue: StringName = &"stag_shell_burst"
## Cơn gió thổi lá vụt qua ống kính lúc vỏ gỗ vỡ (không vị trí, nghe như sát camera).
@export var gust_cue: StringName = &"cs_leaf_gust"
@export var land_cue: StringName = &"stag_heavy_impact"
## Tiếng gầm (file dài): nhỏ dần rồi tắt ngay trước thoại cuối.
@export var roar_cue: StringName = &"wood_stag_roar"

var _boss: EnemyCharacter = null
var _fight_started: bool = false
var _dimmed_by_us: bool = false
var _storm: StagStormSky = null
var _boss_sprite_y := 0.0
var _in_cutscene := false
var _letterbox_shown := false


func _ready() -> void:
	if trigger_area != null and not trigger_area.body_entered.is_connected(_on_trigger_entered):
		trigger_area.body_entered.connect(_on_trigger_entered)
	if not EventBus.entity_died.is_connected(_on_entity_died):
		EventBus.entity_died.connect(_on_entity_died)


func _exit_tree() -> void:
	if _dimmed_by_us:
		_dimmed_by_us = false
		ScreenFX.undim(0.15)
	# Bị nạp lại scene giữa cutscene: trả HUD / bảo vệ / dải đen (CutsceneDirector là autoload, sống qua scene)
	if _in_cutscene:
		_in_cutscene = false
		CutsceneDirector.show_hud(self)
		CutsceneDirector.unprotect_player(self)
	if _letterbox_shown:
		_letterbox_shown = false
		_get_letterbox().hide_bars(0.15)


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


# ============================== Lần đầu: cutscene đầy đủ ==============================

func _play_first_summon_intro(player: Node3D) -> void:
	var world := _world()
	var spawn := _spawn_position()
	_begin_cutscene(player, true)
	var lb := _get_letterbox()
	lb.show_bars(0.12, 0.5)
	_letterbox_shown = true

	# ---- 1. Bước lên đỉnh: máy đứng yên phía camera gameplay, xoay theo người chơi tiến vào cao nguyên trống ----
	var approach := _flat_dir(player.global_position, spawn)
	var inspect := spawn - approach * inspect_distance
	inspect.y = player.global_position.y
	var vantage := inspect + vantage_offset
	var walk_look := Vector3.UP * walk_look_height + approach * walk_look_lead

	var cam := CinematicCamera.create(self, cam_fov)
	await cam.begin(vantage, player.global_position + walk_look, 1.1)
	if not _alive():
		return
	cam.pan_follow(player, walk_look, 3.0)
	if player.has_method("walk_to_point"):
		await player.walk_to_point(inspect, 0.55, 4.5, 0.4)
	else:
		await _wait(1.5)
	if not _alive():
		return
	_face(player, spawn)
	# Dừng chân ngó quanh: máy xoay sang khoảng đỉnh núi trống trước mặt, nhìn hơi chúc xuống đất để người
	# chơi nằm nửa trên khung (hộp thoại ở nửa dưới không che), zoom chậm vào trong lúc thoại
	var p := player.global_position
	await cam.pan_to(p + approach * arrive_look_ahead + Vector3.UP * arrive_look_height, 1.2)
	if not _alive():
		return
	cam.zoom_to(arrive_fov, 6.0)
	await _play_dialog(arrive_timeline, player)
	if not _alive():
		return

	# ---- 2. Bất ngờ mặt đất rung lên ----
	_play_cue(quake_cue, player.global_position)
	ScreenFX.shake(9.0)
	ScreenFX.rumble(4.2, 1.4)
	_quake_ground(world, player.global_position, 4)
	await _wait(0.55)
	if not _alive():
		return

	# ---- 3. Người chơi quay lại phía sau, máy xoay theo (vẫn đứng yên, zoom rộng): rễ cây mọc lên chặn lối ----
	var gate := barrier.global_position if barrier != null else player.global_position - approach * 12.0
	_face(player, gate)
	p = player.global_position
	var turn_look := p.lerp(gate, turn_look_blend)
	turn_look.y = p.y + turn_look_height
	cam.zoom_to(turn_fov, turn_pan_time, Tween.TRANS_SINE, Tween.EASE_IN_OUT)
	await cam.pan_to(turn_look, turn_pan_time, Tween.TRANS_SINE, Tween.EASE_IN_OUT)
	if not _alive():
		return
	if barrier != null:
		barrier.seal(true)
	_play_cue_for(barrier_cue, gate, barrier_sound_time)
	# trôi nhẹ về phía rào trong lúc rễ trồi lên (người chơi vẫn trong khung)
	var drift_look := p.lerp(gate, minf(turn_look_blend + 0.08, 1.0))
	drift_look.y = p.y + turn_look_height + 0.3
	cam.pan_to(drift_look, 1.3, Tween.TRANS_SINE, Tween.EASE_OUT)
	await _wait(1.25)
	if not _alive():
		return

	# ---- 4. Trời đất tối sầm, đất rung, sấm sét — lùi máy ra toàn cảnh đỉnh núi (vẫn phía camera gameplay) ----
	_dimmed_by_us = true
	ScreenFX.dim_world(storm_dim, 1.6)
	_ensure_storm(1.0, 1.8)
	ScreenFX.rumble(3.2, 3.0)
	_face(player, spawn)
	var wide_pos := spawn + storm_wide_offset
	if wide_from_intro_cam and intro_cam != null:
		wide_pos = intro_cam.global_position
	var wide_look := (spawn + player.global_position) * 0.5 + Vector3.UP * 3.5
	cam.zoom_to(cam_fov, 2.6, Tween.TRANS_SINE, Tween.EASE_IN_OUT)
	cam.move_to(wide_pos, wide_look, 2.6, Tween.TRANS_SINE, Tween.EASE_IN_OUT)
	await _wait(0.9)
	if not _alive():
		return
	CinematicFx.lightning(world, _ring_point(spawn, 12.0, -0.6), _storm, 1.5, 0.8, lightning_tint, thunder_cue)
	await _wait(0.85)
	if not _alive():
		return
	CinematicFx.lightning(world, _ring_point(spawn, 10.0, 2.3), _storm, 1.7, 0.9, lightning_tint, thunder_cue)
	await _wait(1.0)
	if not _alive():
		return

	# ---- 5. Mảnh gỗ lần lượt hiện ra, ghép thành Mộc Hươu đang lơ lửng ----
	_spawn_boss_hidden(spawn)
	var fx := _make_assembly(_boss_feet(spawn))
	var swirl := StagFx.spawn(world, "ART-PETALSTORM", 0, spawn, CinematicFx.STAG_PX * 1.8, false,
		assemble_time + 3.2)
	if swirl:
		swirl.modulate = Color(0.8, 1.0, 0.85, 0.75)
	_play_cue(assemble_cue, spawn)
	fx.piece_locked.connect(func(locked: int, _total: int) -> void:
		if locked % 16 == 0:
			ScreenFX.shake(1.6)
			_play_cue(piece_cue, spawn)
	)
	var core_guess := spawn + Vector3.UP * (float_height + 2.2)   # khung dưới chừa khoảng trống dưới móng: thấy rõ đang lơ lửng
	cam.cut(spawn + form_cam_offset, core_guess, cam_fov)
	cam.move_to(spawn + form_push_offset, core_guess + Vector3.UP * 0.3, assemble_time + 0.6,
		Tween.TRANS_SINE, Tween.EASE_IN_OUT)
	ScreenFX.rumble(2.2, assemble_time)
	await fx.assemble(assemble_time)
	if not _alive():
		return
	ScreenFX.shake(4.0)
	await _wait(0.45)
	if not _alive():
		return

	# ---- 6. Cận cảnh: hai mắt bừng sáng ----
	var eyes := fx.get_eyes_global_position()
	cam.cut(eyes + Vector3(0.7, 0.35, eye_cam_distance), eyes, eye_fov)
	cam.move_to(eyes + Vector3(0.35, 0.18, eye_cam_distance * 0.8), eyes, 1.6, Tween.TRANS_SINE, Tween.EASE_OUT)
	await _wait(0.4)
	if not _alive():
		return
	await fx.ignite_eyes(0.6)
	if not _alive():
		return
	CinematicFx.light_pulse(world, eyes + Vector3(0.0, 0.0, 0.8), fx.eye_color, 3.0, 8.0, 0.9)
	await _wait(0.6)
	if not _alive():
		return

	# ---- 7. Vỏ gỗ rung, nứt sáng rồi vỡ tung — Mộc Hươu thật hiện ra ----
	var core := fx.get_core_global_position()
	var burst_pos := spawn + burst_cam_offset
	cam.cut(burst_pos, core, cam_fov)
	cam.move_to(burst_pos.lerp(core, 0.14), core, 1.1, Tween.TRANS_EXPO, Tween.EASE_IN)
	ScreenFX.rumble(3.8, 1.1)
	await fx.crack(1.1)
	if not _alive():
		return
	core = fx.get_core_global_position()
	_burst(fx, world, spawn, core, 1.0)
	_reveal_boss(true)
	ScreenFX.dim_world(fight_dim, 0.9)              # luồng linh khí đẩy lùi bóng tối
	if _storm != null and is_instance_valid(_storm):
		_storm.set_density(0.7, 1.2)
	var kick_dir := (cam.get_position() - core).normalized()
	cam.move_to(cam.get_position() + kick_dir * 3.2 + Vector3.UP * 0.5, core, 0.6, Tween.TRANS_EXPO, Tween.EASE_OUT)
	await _wait(1.0)
	if not _alive():
		return

	# ---- 8. Mộc Hươu hạ xuống đất và gầm lên (góc máy thấp hất lên) ----
	cam.cut(spawn + hero_cam_offset, spawn + Vector3.UP * (hero_look_height + float_height * 0.6), hero_fov)
	cam.move_to(spawn + hero_cam_offset * 0.92, spawn + Vector3.UP * hero_look_height, 2.6,
		Tween.TRANS_SINE, Tween.EASE_OUT)
	await _descend_boss(0.75, world, spawn)
	if not _alive():
		return
	await _wait(0.25)
	if not _alive():
		return
	_roar(world)
	cam.zoom_to(hero_fov - 4.0, 1.5, Tween.TRANS_EXPO, Tween.EASE_OUT)
	await _wait(1.7)
	if not _alive():
		return

	# ---- Thoại cuối: hai nhân vật đối mặt ----
	AudioManager.stop_sound(roar_cue, 1.2)
	_face(player, spawn)
	if _boss_valid():
		_face(_boss, player.global_position)       # hết gầm: quay sang đối mặt người chơi, không nhìn chằm vào máy
	var mid := (player.global_position + spawn) * 0.5
	cam.zoom_to(cam_fov, 1.3)
	await cam.move_to(mid + two_shot_offset, mid + Vector3.UP * 2.6, 1.3)
	if not _alive():
		return
	await _play_dialog(awaken_timeline, player)
	if not _alive():
		return

	# ---- Vào trận ----
	ScreenFX.dim_world(fight_dim, 1.2)
	_stop_storm(3.0)
	lb.hide_bars(0.45)
	_letterbox_shown = false
	await cam.end()
	if not _alive():
		return
	_end_cutscene(player)
	_activate_boss(player)


# ============================== Lần quay lại: bản rút gọn ==============================

func _play_short_reengage(player: Node3D) -> void:
	# Giữ camera gameplay, không thoại: rào khóa, trời tối, mảnh gỗ ghép nhanh rồi vỡ (~4 s).
	var world := _world()
	var spawn := _spawn_position()
	_begin_cutscene(player, false)
	_dimmed_by_us = true
	ScreenFX.dim_world(storm_dim, 0.6)
	_ensure_storm(0.9, 0.8)
	ScreenFX.rumble(4.5, 1.0)
	ScreenFX.shake(7.5)
	if barrier != null:
		barrier.seal(true)
		_play_cue_for(barrier_cue, barrier.global_position, barrier_sound_time)
	_face(player, spawn)

	_spawn_boss_hidden(spawn)
	var fx := _make_assembly(_boss_feet(spawn))
	_play_cue(assemble_cue, spawn)
	CinematicFx.lightning(world, _ring_point(spawn, 11.0, -0.8), _storm, 1.3, 0.6, lightning_tint, thunder_cue)
	await fx.assemble(assemble_time_retry)
	if not _alive():
		return
	await fx.ignite_eyes(0.3)
	if not _alive():
		return
	await fx.crack(0.45)
	if not _alive():
		return
	_burst(fx, world, spawn, fx.get_core_global_position(), 0.8)
	_reveal_boss(false)
	await _wait(0.35)
	if not _alive():
		return
	await _descend_boss(0.45, world, spawn)
	if not _alive():
		return

	ScreenFX.dim_world(fight_dim, 0.6)
	_stop_storm(2.0)
	_end_cutscene(player)
	_activate_boss(player)


# ============================== Mộc Hươu ==============================

## Sinh Mộc Hươu ẩn (chưa hiện), đứng yên quay mặt xuống, chờ các mảnh gỗ ghép xong.
func _spawn_boss_hidden(spawn_pos: Vector3) -> void:
	var stag := wood_stag_scene.instantiate() as EnemyCharacter
	if stag == null:
		return
	add_child(stag)
	stag.global_position = spawn_pos
	stag.home_position = spawn_pos
	stag.set(&"ai_paused", true)
	stag.lock_movement(60.0)
	stag.change_direction("down")
	stag.visible = false
	_boss = stag
	var spr := _boss_sprite()
	if spr != null:
		_boss_sprite_y = spr.position.y
		var smat := spr.material_override as ShaderMaterial
		if smat != null:
			smat.set_shader_parameter(&"dissolve_edge_color", Color(spirit_color, 1.0))
			smat.set_shader_parameter(&"dissolve_amount", 1.0)


## Mộc Hươu thật hiện ra giữa lõi sáng (đang lơ lửng ở độ cao các mảnh gỗ đã ghép).
func _reveal_boss(slow: bool) -> void:
	if not _boss_valid():
		return
	_boss.visible = true
	var spr := _boss_sprite()
	if spr == null:
		return
	spr.position.y = _boss_sprite_y + float_height
	spr.set_instance_shader_parameter(&"dim_exempt", reveal_glow)
	var t := 0.55 if slow else 0.3
	var smat := spr.material_override as ShaderMaterial
	if smat != null:
		var tw := create_tween()
		tw.tween_method(
			func(v: float) -> void:
				if is_instance_valid(smat):
					smat.set_shader_parameter(&"dissolve_amount", v),
			1.0, 0.0, t
		).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	else:
		spr.modulate = Color(0.6, 1.0, 0.8, 0.0)
		create_tween().tween_property(spr, "modulate", Color.WHITE, t).set_trans(Tween.TRANS_SINE)


## Hạ từ thế lơ lửng xuống đất: chạm đất thì rung, vòng nứt + bụi.
func _descend_boss(duration: float, world: Node, spawn: Vector3) -> void:
	var spr := _boss_sprite()
	if spr == null:
		return
	var tw := create_tween()
	tw.tween_property(spr, "position:y", _boss_sprite_y, duration).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	await tw.finished
	if not _alive():
		return
	ScreenFX.shake(12.0)
	ScreenFX.rumble(4.0, 0.5)
	_play_cue(land_cue, spawn)
	CinematicFx.ground_ring(world, "ART-SLAMG", 0, spawn, 1.8, Color(0.9, 1.0, 0.9))
	_quake_ground(world, spawn, 5, 3.5)


## Gầm vang: animation enrage + sóng gầm ở đầu + rung.
func _roar(world: Node) -> void:
	if not _boss_valid():
		return
	_boss.play_overlay_animation("enrage", 1.6)
	var head := _boss.get_node_or_null("HeadPoint") as Node3D
	var head_pos := head.global_position if head != null else _boss.global_position + Vector3.UP * 5.0
	CinematicFx.ground_ring(world, "ART-BURSTG", 0, _boss.global_position, 1.6, Color(0.7, 1.0, 0.78, 0.9))
	CinematicFx.light_pulse(world, head_pos, spirit_color, 4.0, 16.0, 1.1, 0.12)
	_play_cue(roar_cue, head_pos)
	ScreenFX.shake(8.0)
	ScreenFX.rumble(4.5, 1.3)
	if _storm != null and is_instance_valid(_storm):
		_storm.flash(0.6, 0.5)


func _activate_boss(player: Node3D) -> void:
	if not _boss_valid():
		return
	var spr := _boss_sprite()
	if spr != null:
		spr.position.y = _boss_sprite_y
		create_tween().tween_method(
			func(v: float) -> void:
				if is_instance_valid(spr):
					spr.set_instance_shader_parameter(&"dim_exempt", v),
			reveal_glow, 0.0, 1.5)
	_boss.visible = true
	_boss.unlock_movement()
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
	_stop_storm(1.6)
	if barrier != null:
		barrier.unseal(true)
	EventBus.toast_requested.emit(
		null,
		"Mộc Hươu đã lắng dịu!",
		"Linh thú đã tan trở về rừng sâu. Hãy quay lại Mộc Thành báo cáo với Chủ thành.",
		"normal"
	)


# ============================== Hiệu ứng ==============================

func _make_assembly(feet: Vector3) -> WoodStagAssemblyFx:
	var fx := WoodStagAssemblyFx.new()
	fx.name = "WoodStagAssembly"
	fx.float_height = float_height
	fx.spirit_color = spirit_color
	add_child(fx)
	fx.global_position = feet
	return fx


## Vỏ gỗ vỡ tung: hitstop, chớp sáng, rung mạnh, sóng xung kích dán đất, bùng sáng, gió thổi lá qua ống kính.
func _burst(fx: WoodStagAssemblyFx, world: Node, spawn: Vector3, core: Vector3, strength: float) -> void:
	fx.burst(strength)
	ScreenFX.hitstop(0.09 * strength)
	ScreenFX.flash(0.9 * strength, 0.55, Color(0.82, 1.0, 0.88))
	ScreenFX.shake(16.0 * strength)
	ScreenFX.rumble(6.0 * strength, 0.8)
	if _storm != null and is_instance_valid(_storm):
		_storm.flash(1.0, 0.5)
	AudioManager.stop_sound(assemble_cue, 0.4)
	_play_cue(burst_cue, core)
	if gust_cue != &"":
		AudioManager.play_ui(gust_cue)
	CinematicFx.ground_ring(world, "ART-BURSTG", 0, spawn, 2.4 * strength, Color(0.78, 1.0, 0.82))
	CinematicFx.ground_ring(world, "ART-NOVAG", 2, spawn, 1.8 * strength, Color(0.55, 1.0, 0.7, 0.85))
	var air := StagFx.spawn(world, "ART-BURSTA", 0, core, CinematicFx.STAG_PX * 2.0 * strength)
	if air:
		air.no_depth_test = true
		air.render_priority = 2
	CinematicFx.light_pulse(world, core, spirit_color, 14.0 * strength, 42.0, 1.3)
	WindGustLeaves.blow(self, 1)


## Mặt đất nứt + bụi bốc lên quanh center.
func _quake_ground(world: Node, center: Vector3, count: int, radius := 2.5) -> void:
	CinematicFx.ground_ring(world, "ART-SLAMG", 0, center, 1.2, Color(0.85, 0.8, 0.7))
	for i in count:
		var p := _ring_point(center, randf_range(radius * 0.4, radius), randf() * TAU)
		var dust := StagFx.spawn(world, "DUST", 0, p + Vector3.UP * 0.2, CinematicFx.STAG_PX * randf_range(0.9, 1.4),
			randf() < 0.5)
		if dust:
			dust.modulate = Color(0.85, 0.8, 0.72, 0.9)


func _ensure_storm(density: float, time: float) -> void:
	if _storm == null or not is_instance_valid(_storm):
		_storm = StagStormSky.new()
		_storm.name = "SummitStorm"
		_storm.follow = self
		_storm.mist_color = storm_mist_color
		_storm.sun_tint = storm_sun_tint
		_storm.ambient_tint = storm_ambient_tint
		add_child(_storm)
	_storm.set_density(density, time)


func _stop_storm(time: float) -> void:
	if _storm != null and is_instance_valid(_storm):
		_storm.stop(time)
	_storm = null


# ============================== Tiện ích ==============================

func _begin_cutscene(player: Node3D, hide_hud: bool) -> void:
	_in_cutscene = true
	_set_player_controls(player, false)
	CutsceneDirector.protect_player(self)
	if hide_hud:
		CutsceneDirector.hide_hud(self)
		CinematicCamera.set_gameplay_hud_hidden(self, true)
	EventBus.interact_prompt_hidden.emit()


func _end_cutscene(player: Node3D) -> void:
	_in_cutscene = false
	CutsceneDirector.show_hud(self)
	if not CutsceneDirector.is_hud_hidden():
		CinematicCamera.set_gameplay_hud_hidden(self, false)
	CutsceneDirector.unprotect_player(self)
	_set_player_controls(player, true)


func _play_dialog(timeline: String, player: Node3D) -> void:
	if timeline == "":
		return
	DialogManager.start(timeline)
	while DialogManager.is_running():
		var finished: String = await DialogManager.dialog_ended
		if finished == timeline or "/" + timeline + "." in finished:
			break
	# DialogManager bật lại điều khiển khi hết thoại → khóa lại vì cutscene còn tiếp
	_set_player_controls(player, false)


func _set_player_controls(player: Node3D, on: bool) -> void:
	if player != null and is_instance_valid(player) and player.has_method("set_controls_enabled"):
		player.set_controls_enabled(on)


func _face(actor: Node3D, target: Vector3) -> void:
	if is_instance_valid(actor) and actor is BaseCharacter:
		(actor as BaseCharacter).change_direction(CinematicFx.direction_towards(actor.global_position, target))


func _boss_valid() -> bool:
	return _boss != null and is_instance_valid(_boss)


func _boss_sprite() -> Sprite3D:
	if not _boss_valid():
		return null
	return _boss.get_node_or_null("Sprite3D") as Sprite3D


## Điểm chân Mộc Hươu (gốc Sprite3D) — nơi đặt khối mảnh gỗ cho chân trùng chân.
func _boss_feet(fallback: Vector3) -> Vector3:
	var spr := _boss_sprite()
	return spr.global_position if spr != null else fallback


func _spawn_position() -> Vector3:
	return boss_spawn_point.global_position if boss_spawn_point != null else global_position


func _world() -> Node:
	var scene := get_tree().current_scene
	return scene if scene != null else self


func _flat_dir(from: Vector3, to: Vector3) -> Vector3:
	var d := Vector3(to.x - from.x, 0.0, to.z - from.z)
	return d.normalized() if d.length_squared() > 0.0001 else Vector3.FORWARD


func _ring_point(center: Vector3, radius: float, angle: float) -> Vector3:
	return center + Vector3(cos(angle) * radius, 0.0, sin(angle) * radius)


func _play_cue(cue: StringName, pos: Vector3) -> void:
	if cue != &"":
		AudioManager.play_at(cue, pos)


## Phát cue (file dài) rồi nhỏ dần và tắt sau hold giây.
func _play_cue_for(cue: StringName, pos: Vector3, hold: float, fade := 0.8) -> void:
	if cue == &"":
		return
	AudioManager.play_at(cue, pos)
	get_tree().create_timer(hold).timeout.connect(func() -> void: AudioManager.stop_sound(cue, fade))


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
