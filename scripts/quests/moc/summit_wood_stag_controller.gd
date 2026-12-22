class_name SummitWoodStagController
extends Node3D

## Điều phối sự kiện đỉnh núi cao nhất & trận Boss cuối Mộc Hươu (MQ-MOC-08) mà KHÔNG sửa wood_stag.gd:
## - Trước khi xong nghi lễ MQ-MOC-07 (moc.ritual.done) hoặc sau khi đã thắng (moc.summit.stag_defeated):
##   đỉnh núi trống yên bình, Mộc Hươu không xuất hiện, rào rễ cây mở.
## - Lần đầu bước lên đỉnh sau MQ-MOC-07 (bật moc.summit.reached + moc.summit.intro_seen) — cutscene:
##     1. Máy quay qua vai theo chân người chơi bước vào cao nguyên trống → thoại "yên ắng quá".
##     2. Bất ngờ mặt đất rung lên, nứt toác, bụi bốc quanh chân.
##     3. Camera quay lại phía sau: rễ cây (BossArenaBarrier) trồi lên chặn lối xuống.
##     4. Trời đất tối sầm (StagStormSky + dim), máy vòng lại ra trước, cẩu lên toàn cảnh, sấm sét giáng quanh đỉnh núi.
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

## Đường dẫn chứ không phải PackedScene: gán PackedScene thì boss (hơn 170 MB ảnh) bị nạp cùng map dù chưa gặp.
@export_file("*.tscn") var wood_stag_scene_path := "res://scenes/enemy/moc/wood_stag/wood_stag.tscn"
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
## Tầm nhìn xa của máy quay cutscene (m). Nhỏ lại để cảnh quay ngang về cổng rễ không vẽ cả khu rừng
## dưới chân núi (CinematicCamera mặc định 400 m). Thấy rừng xa bị cắt cụt thì tăng lên 140–160.
@export var cinematic_far := 110.0
## Góc qua vai lúc bước vào đỉnh: lùi sau người chơi / cao / lệch ngang (dương = lệch về phía +Z, phía camera gameplay).
@export var shoulder_back := 7.0
@export var shoulder_height := 3.3
@export var shoulder_side := 2.2
## Góc nghiêng ngang lúc người chơi dừng lại ngó quanh (thoại "yên ắng quá"): đứng lệch sang bên,
## người chơi ở nửa trên khung để không bị hộp thoại che.
@export var look_around_side := 7.5
@export var look_around_back := 2.0
@export var look_around_height := 2.0
## Góc ngược (camera quay lại phía sau nhìn rễ cây chặn lối): đứng trước mặt người chơi bấy nhiêu mét.
@export var reverse_front := 6.5
@export var reverse_height := 2.4
@export var reverse_side := 1.8
## Thời gian cú quay lại phía sau. Ngắn quá (bản đầu 0,6 s) thì hướng nhìn đổi gần 180° quá nhanh, trông giật.
@export_range(0.3, 3.0, 0.05) var reverse_turn_time := 0.9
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

@export_group("Nhạc & tiếng nền")
## Sau nghi lễ MQ-MOC-07 cho tới khi hạ Mộc Hươu: thay nhạc khu, tắt tiếng chim / côn trùng (lớp ambience).
@export var tension_music: AudioStream = preload("res://assets/audio/final boss/fast_paced_dramatic.mp3")
@export_range(-40.0, 12.0) var tension_music_db := -4.0
## Bước qua ranh giới đỉnh núi: nhạc nhỏ dần rồi tắt hẳn trong bấy nhiêu giây.
@export var tension_fade_out := 1.2
## Tiếng tim đập (lặp) lúc người chơi bước vào đỉnh núi, tắt khi thực thể nói xong.
@export var heartbeat_sound: AudioStream = preload("res://assets/audio/character/hearbeat.mp3")
@export_range(-40.0, 12.0) var heartbeat_db := 0.0
@export var heartbeat_fade_in := 0.8
## Phát ngay sau câu "...ngay dưới chân ngươi." (cuối timeline arrive_timeline), giữ tới khi hạ Mộc Hươu.
@export var boss_appear_music: AudioStream = preload("res://assets/audio/final boss/background_boss_appear.mp3")
@export_range(-40.0, 12.0) var boss_appear_music_db := 0.0
## Nhạc trận đánh: phát đoạn mở đầu 1 lần rồi tự chuyển sang đoạn lặp (không hở).
## Đoạn start phải TẮT loop, đoạn loop phải BẬT loop (Forward) trong tab Import.
@export var boss_fight_start_music: AudioStream = preload("res://assets/audio/final boss/boss_background_start.wav")
@export var boss_fight_loop_music: AudioStream = preload("res://assets/audio/final boss/boss_background_loop.wav")
@export_range(-40.0, 12.0) var boss_fight_music_db := 0.0
## Thời gian chuyển từ nhạc Mộc Hươu xuất hiện sang nhạc trận đánh.
@export var boss_fight_music_fade := 0.6
## GĐ2 bị hạ (bắt đầu cảnh chuyển GĐ3): nhạc trận nhỏ dần rồi tắt hẳn trong bấy nhiêu giây.
@export var phase3_silence_fade := 2.0
## Nhạc GĐ3: bật lúc kén vỡ, phát đoạn start 1 lần rồi lặp đoạn loop.
@export var phase3_start_music: AudioStream = preload("res://assets/audio/final boss/boss_phase3_background_start.mp3")
@export var phase3_loop_music: AudioStream = preload("res://assets/audio/final boss/boss_phase3_background_loop.mp3")
@export_range(-40.0, 12.0) var phase3_music_db := 0.0
@export var phase3_music_fade := 0.3
## Chờ bấy nhiêu giây sau lúc kén vỡ rồi mới vào nhạc GĐ3.
@export var phase3_music_delay := 1.0

## Khóa nhạc đè trong AudioManager (xếp chồng: căng thẳng → im lặng → Mộc Hươu xuất hiện).
const MUSIC_TENSION := &"moc_summit_tension"
const MUSIC_SILENCE := &"moc_summit_silence"
const MUSIC_BOSS_APPEAR := &"moc_summit_boss_appear"
const MUSIC_BOSS_FIGHT := &"moc_summit_boss_fight"
const MUSIC_P3_SILENCE := &"moc_summit_p3_silence"
const MUSIC_P3_FIGHT := &"moc_summit_p3_fight"
## Thứ tự xếp chồng (dưới → trên). Gỡ theo đúng thứ tự này để chỉ chuyển bài 1 lần.
const MUSIC_KEYS: Array[StringName] = [MUSIC_TENSION, MUSIC_SILENCE, MUSIC_BOSS_APPEAR, MUSIC_BOSS_FIGHT,
	MUSIC_P3_SILENCE, MUSIC_P3_FIGHT]

var _boss: EnemyCharacter = null
var _boss_scene: PackedScene = null
var _fight_started: bool = false
var _dimmed_by_us: bool = false
var _storm: StagStormSky = null
var _boss_sprite_y := 0.0
var _in_cutscene := false
var _letterbox_shown := false
var _heartbeat: AudioStreamPlayer = null
var _boss_fight_stream: AudioStream = null
var _phase3_stream: AudioStream = null


func _ready() -> void:
	add_to_group(&"moc_summit_controller")
	if trigger_area != null and not trigger_area.body_entered.is_connected(_on_trigger_entered):
		trigger_area.body_entered.connect(_on_trigger_entered)
	if not EventBus.entity_died.is_connected(_on_entity_died):
		EventBus.entity_died.connect(_on_entity_died)
	if not EventBus.flag_changed.is_connected(_on_tension_flag_changed):
		EventBus.flag_changed.connect(_on_tension_flag_changed)
	if _boss_is_next():
		ensure_boss_loaded()
	# Deferred: chạy sau AreaAudio._ready() để đè nhạc khu (load save / hồi sinh khi đã xong nghi lễ).
	call_deferred("_sync_tension_audio")


func _exit_tree() -> void:
	# AudioManager là autoload: nhạc đè sống qua đổi scene → gỡ hết. Vào lại wood.tscn thì _ready bật lại.
	# Gỡ khóa dưới trước, khóa trên cùng sau cùng → chỉ chuyển bài 1 lần.
	_pop_all_music(0.5)
	# Đã nạp sẵn mà chưa dùng: nhận về rồi bỏ, nếu không ResourceLoader giữ boss trong bộ nhớ mãi.
	if _boss_scene == null and ResourceLoader.load_threaded_get_status(wood_stag_scene_path) == ResourceLoader.THREAD_LOAD_LOADED:
		ResourceLoader.load_threaded_get(wood_stag_scene_path)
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
	if not ResourceLoader.exists(wood_stag_scene_path):
		push_warning("SummitWoodStagController: không có scene boss '%s'" % wood_stag_scene_path)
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
	# Nạp nền VFX GĐ1 + GĐ2 trong lúc chiếu cutscene → chiêu đầu tiên trong trận không khựng.
	StagFx.preload_phase(0)
	StagFx.preload_phase(1)
	_begin_cutscene(player, true)
	# Bước qua ranh giới: nhạc căng thẳng nhỏ dần rồi tắt hẳn
	AudioManager.push_music(MUSIC_SILENCE, null, 0.0, tension_fade_out)
	var lb := _get_letterbox()
	lb.show_bars(0.12, 0.5)
	_letterbox_shown = true

	# ---- 1. Bước lên đỉnh: máy qua vai bám theo người chơi tiến vào cao nguyên trống ----
	var approach := _flat_dir(player.global_position, spawn)
	var lateral := Vector3.UP.cross(approach)   # với bố cục hiện tại: +Z (phía camera gameplay)
	var inspect := spawn - approach * inspect_distance
	inspect.y = player.global_position.y
	var shoulder := -approach * shoulder_back + Vector3.UP * shoulder_height + lateral * shoulder_side
	var empty_look := spawn + Vector3.UP * 0.6

	var cam := CinematicCamera.create(self, cam_fov, cinematic_far)
	await cam.begin(player.global_position + shoulder, empty_look, 1.1)
	if not _alive():
		return
	cam.track(player, shoulder, empty_look, 2.2)
	_start_heartbeat()
	if player.has_method("walk_to_point"):
		await player.walk_to_point(inspect, 0.55, 4.5, 0.4)
	else:
		await _wait(1.5)
	if not _alive():
		return
	_face(player, spawn)
	# Dừng chân ngó quanh: máy lia ngang ra góc nghiêng — người chơi bên phải khung, khoảng đỉnh núi trống
	# trước mặt ở giữa/trái; khung nhìn ngang tầm để hộp thoại (nửa dưới màn hình) không che người chơi
	var p := player.global_position
	var around_pos := p + lateral * look_around_side - approach * look_around_back + Vector3.UP * look_around_height
	var around_look := p + approach * 2.0 + Vector3.UP * 0.4
	await cam.arc_to(p, around_pos, around_look, 1.2)
	if not _alive():
		return
	cam.move_to(around_pos + approach * 1.0, around_look + approach * 0.5, 6.0)
	await _play_dialog(arrive_timeline, player)
	if not _alive():
		return
	# Thực thể vừa nói "...ngay dưới chân ngươi.": tắt tim đập, vào nhạc Mộc Hươu xuất hiện
	_stop_heartbeat(0.5)
	_push_boss_appear_music(0.4)

	# ---- 2. Bất ngờ mặt đất rung lên ----
	_play_cue(quake_cue, player.global_position)
	ScreenFX.shake(9.0)
	ScreenFX.rumble(4.2, 1.4)
	_quake_ground(world, player.global_position, 4)
	await _wait(0.55)
	if not _alive():
		return

	# ---- 3. Camera quay lại phía sau: rễ cây mọc lên chặn lối ----
	var gate := barrier.global_position if barrier != null else player.global_position - approach * 12.0
	_face(player, gate)
	var reverse_pos := player.global_position + approach * reverse_front \
		+ Vector3.UP * reverse_height + lateral * reverse_side
	await cam.arc_to(player.global_position, reverse_pos, gate + Vector3.UP * 1.6, reverse_turn_time,
		Tween.TRANS_SINE, Tween.EASE_IN_OUT)
	if not _alive():
		return
	if barrier != null:
		barrier.seal(true)
	_play_cue_for(barrier_cue, gate, barrier_sound_time)
	cam.move_to(reverse_pos + (gate - reverse_pos).normalized() * 1.4, gate + Vector3.UP * 2.2, 1.3,
		Tween.TRANS_SINE, Tween.EASE_OUT)
	await _wait(1.25)
	if not _alive():
		return

	# ---- 4. Trời đất tối sầm, đất rung, sấm sét — máy vòng lại ra trước, cẩu lên toàn cảnh đỉnh núi ----
	_dimmed_by_us = true
	ScreenFX.dim_world(storm_dim, 1.6)
	_ensure_storm(1.0, 1.8)
	ScreenFX.rumble(3.2, 3.0)
	_face(player, spawn)
	var wide_pos := spawn + storm_wide_offset
	if wide_from_intro_cam and intro_cam != null:
		wide_pos = intro_cam.global_position
	var wide_look := (spawn + player.global_position) * 0.5 + Vector3.UP * 3.5
	cam.arc_to(player.global_position, wide_pos, wide_look, 2.6, Tween.TRANS_SINE, Tween.EASE_IN_OUT)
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
	StagFx.preload_phase(0)
	StagFx.preload_phase(1)
	_begin_cutscene(player, false)
	_push_boss_appear_music(0.6)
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

## Nghi lễ đã xong và boss chưa bị hạ: người chơi sắp lên đỉnh núi.
func _boss_is_next() -> bool:
	return (ritual_done_flag == "" or WorldState.is_set(ritual_done_flag)) \
		and not (defeat_flag != "" and WorldState.is_set(defeat_flag))


## Nạp scene boss một lần và giữ lại tới khi hạ boss. Trên PC chỉ bắt đầu nạp ở luồng nền, gọi với
## wait = true (ngay trước khi sinh boss) thì chờ nạp xong. Trên web nạp luôn ở luồng chính (xem AreaLoader).
func ensure_boss_loaded(wait := false) -> void:
	if _boss_scene != null:
		return
	var status := ResourceLoader.load_threaded_get_status(wood_stag_scene_path)
	if status == ResourceLoader.THREAD_LOAD_IN_PROGRESS or status == ResourceLoader.THREAD_LOAD_LOADED:
		if wait:
			_boss_scene = ResourceLoader.load_threaded_get(wood_stag_scene_path) as PackedScene
	elif wait or OS.has_feature("web"):
		_boss_scene = load(wood_stag_scene_path) as PackedScene
	else:
		ResourceLoader.load_threaded_request(wood_stag_scene_path)


## Sinh Mộc Hươu ẩn (chưa hiện), đứng yên quay mặt xuống, chờ các mảnh gỗ ghép xong.
func _spawn_boss_hidden(spawn_pos: Vector3) -> void:
	ensure_boss_loaded(true)
	var stag := _boss_scene.instantiate() as EnemyCharacter if _boss_scene else null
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
	if stag.has_signal(&"phase_changed"):
		stag.phase_changed.connect(_on_boss_phase_changed)
	# Nhạc GĐ3 vào sau khi cảnh chuyển GĐ3 xong hẳn (giữ góc máy + aura), không phải ngay lúc kén vỡ.
	if stag.has_signal(&"final_phase3_ready"):
		stag.connect(&"final_phase3_ready", _on_boss_cocoon_burst)
	elif stag.has_signal(&"final_cocoon_burst"):
		stag.connect(&"final_cocoon_burst", _on_boss_cocoon_burst)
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
	_push_boss_fight_music()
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
	_boss_scene = null
	ScreenFX.flash(0.75, 0.70, Color(0.64, 1.0, 0.82))
	ScreenFX.shake(7.5)

	# Mộc Hươu phát sáng tan dần vào rừng, trời quang đãng trở lại, lối ra mở
	await get_tree().create_timer(0.6).timeout
	if not is_inside_tree():
		return
	_dimmed_by_us = false
	ScreenFX.undim(1.6)
	_stop_storm(1.6)
	_end_summit_audio(2.5)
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


# ============================== Nhạc & tiếng nền ==============================

func _on_tension_flag_changed(flag: String, _value: Variant) -> void:
	if flag == ritual_done_flag or flag == defeat_flag:
		_sync_tension_audio()
		if _boss_is_next():
			ensure_boss_loaded()


## Đã xong nghi lễ mà chưa hạ Mộc Hươu (và chưa vào cutscene đỉnh núi): bật nhạc căng thẳng.
func _sync_tension_audio() -> void:
	if not is_inside_tree() or _fight_started:
		return
	if WorldState.is_set(ritual_done_flag) and not WorldState.is_set(defeat_flag):
		start_tension_audio(2.0)


## Nhạc căng thẳng thay nhạc khu + tắt tiếng chim / côn trùng. Cutscene nghi lễ gọi qua group
## "moc_summit_controller" ngay lúc kết thúc để chuyển thẳng sang, không quay về nhạc khu.
func start_tension_audio(fade := 2.0) -> void:
	if tension_music == null or _fight_started:
		return
	AudioManager.push_music(MUSIC_TENSION, tension_music, tension_music_db, fade)
	_set_ambience_muted(true, fade)


## Nhạc Mộc Hươu xuất hiện chỉ phát 1 lần (không lặp), dù file import đang bật loop.
var _boss_appear_once: AudioStream = null

func _push_boss_appear_music(fade: float) -> void:
	if boss_appear_music == null:
		return
	if _boss_appear_once == null:
		_boss_appear_once = boss_appear_music.duplicate()
		if _boss_appear_once is AudioStreamMP3:
			(_boss_appear_once as AudioStreamMP3).loop = false
		elif _boss_appear_once is AudioStreamOggVorbis:
			(_boss_appear_once as AudioStreamOggVorbis).loop = false
		elif _boss_appear_once is AudioStreamWAV:
			(_boss_appear_once as AudioStreamWAV).loop_mode = AudioStreamWAV.LOOP_DISABLED
	AudioManager.push_music(MUSIC_BOSS_APPEAR, _boss_appear_once, boss_appear_music_db, fade)


## Vào trận: đoạn start phát hết thì AudioStreamInteractive tự nhảy sang đoạn loop.
func _push_boss_fight_music() -> void:
	var stream := _get_boss_fight_stream()
	if stream != null:
		AudioManager.push_music(MUSIC_BOSS_FIGHT, stream, boss_fight_music_db, boss_fight_music_fade)


## Giữ lại stream đã ghép để AudioManager nhận ra cùng bài, không phát lại từ đầu.
func _get_boss_fight_stream() -> AudioStream:
	if _boss_fight_stream == null:
		_boss_fight_stream = _make_start_loop_stream(boss_fight_start_music, boss_fight_loop_music)
	return _boss_fight_stream


## GĐ2 bị hạ (phase 1 → 2, cảnh chuyển GĐ3 bắt đầu): nhạc trận nhỏ dần rồi tắt hẳn.
func _on_boss_phase_changed(new_phase: int) -> void:
	# Vừa sang GĐ mới → nạp nền VFX của GĐ kế tiếp (GĐ hiện tại đã nạp từ trước).
	StagFx.preload_phase(new_phase + 1)
	if new_phase >= 2 and _boss_valid() and not WorldState.is_set(defeat_flag):
		AudioManager.push_music(MUSIC_P3_SILENCE, null, 0.0, phase3_silence_fade)


## Cảnh chuyển GĐ3 xong (kén vỡ + giữ góc máy, aura đã nhỏ lại): phát nhạc GĐ3 (start 1 lần → loop).
func _on_boss_cocoon_burst() -> void:
	if phase3_music_delay > 0.0:
		await get_tree().create_timer(phase3_music_delay).timeout
		if not is_inside_tree() or not _boss_valid() or WorldState.is_set(defeat_flag):
			return
	if _phase3_stream == null:
		_phase3_stream = _make_start_loop_stream(phase3_start_music, phase3_loop_music)
	if _phase3_stream != null:
		AudioManager.push_music(MUSIC_P3_FIGHT, _phase3_stream, phase3_music_db, phase3_music_fade)


## Ghép start → loop thành 1 stream: start phát hết thì AudioStreamInteractive tự nhảy sang loop (không hở).
## Start phải TẮT loop, loop phải BẬT loop trong tab Import.
func _make_start_loop_stream(start: AudioStream, loop: AudioStream) -> AudioStream:
	if start == null:
		return loop
	if loop == null:
		return start
	var s := AudioStreamInteractive.new()
	s.clip_count = 2
	s.set_clip_name(0, &"start")
	s.set_clip_stream(0, start)
	s.set_clip_auto_advance(0, AudioStreamInteractive.AUTO_ADVANCE_ENABLED)
	s.set_clip_auto_advance_next_clip(0, 1)
	s.set_clip_name(1, &"loop")
	s.set_clip_stream(1, loop)
	s.initial_clip = 0
	return s


func _pop_all_music(fade: float) -> void:
	for key in MUSIC_KEYS:
		AudioManager.pop_music(key, fade)


## Hạ Mộc Hươu: gỡ hết nhạc đè (trả nhạc khu) và bật lại âm môi trường.
func _end_summit_audio(fade: float) -> void:
	_stop_heartbeat(0.3)
	_pop_all_music(fade)
	_set_ambience_muted(false, fade)


## Tắt / bật lại 2 lớp ambience của khu (lấy lại stream & âm lượng từ node AreaAudio của scene).
func _set_ambience_muted(muted: bool, fade: float) -> void:
	if muted:
		AudioManager.set_ambience(null, 0.0, fade, 0)
		AudioManager.set_ambience(null, 0.0, fade, 1)
		return
	for n in _world().get_children():
		if n is AreaAudio:
			var aa := n as AreaAudio
			AudioManager.set_ambience(aa.ambience, aa.ambience_volume_db, fade, 0)
			AudioManager.set_ambience(aa.ambience_2, aa.ambience_2_volume_db, fade, 1)
			return


## Tiếng tim đập không vị trí (bus SFX), lặp nhờ bật Loop trong tab Import.
func _start_heartbeat() -> void:
	if heartbeat_sound == null:
		return
	if _heartbeat == null or not is_instance_valid(_heartbeat):
		_heartbeat = AudioStreamPlayer.new()
		_heartbeat.name = "Heartbeat"
		_heartbeat.bus = &"SFX"
		add_child(_heartbeat)
	_heartbeat.stream = heartbeat_sound
	_heartbeat.volume_db = -60.0
	_heartbeat.play()
	create_tween().tween_property(_heartbeat, "volume_db", heartbeat_db, heartbeat_fade_in) \
		.set_trans(Tween.TRANS_SINE)


func _stop_heartbeat(fade_out := 0.5) -> void:
	if _heartbeat == null or not is_instance_valid(_heartbeat) or not _heartbeat.playing:
		return
	var hb := _heartbeat
	var tw := create_tween()
	tw.tween_property(hb, "volume_db", -60.0, fade_out).set_trans(Tween.TRANS_SINE)
	tw.tween_callback(hb.stop)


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
