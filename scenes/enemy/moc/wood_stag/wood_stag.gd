class_name WoodStag
extends LandEnemy

## Boss cuối map Mộc: Mộc Hươu (bộ chiêu sáng tạo hệ Mộc, artifact "Mộc Hươu – Bộ chiêu hệ Mộc").
## - Thân: 3 AnimationLibrary phase1/2/3 (wood_stag_v3_phase*_animations.tres), mỗi animation một sheet 8-bit
##   dùng bảng màu (tools/sprite_palette), nên hit_flash_palette.gdshader được đồng bộ sprite_texture và
##   palette_row mỗi lần đổi texture. Vị trí chân do track Sprite3D:offset trong animation lo.
## - Chọn đòn như AI của artifact: hết khoảng nghỉ giữa 2 chiêu đặc biệt thì bốc ngẫu nhiên 1 chiêu đặc
##   biệt đã hồi; không thì dùng đòn thường theo tầm (gần → xa). Không có đòn nào: Chase đi tới.
## - Điểm phát VFX (miệng, đỉnh đầu giữa hai gạc) đọc theo đúng frame đang hiện (wood_stag_v2_points.json).
## - Chuyển GĐ theo data.phases (EnemyPhase, vd. 66%): cảnh hắc hóa GĐ1 → GĐ2 (play_phase_shift), xem preview
##   artifact "Mộc Hươu hắc hóa · chuyển GĐ2". Sprite thân đổi theo visual_phase() (chậm hơn phase thật tới lúc vỡ vỏ).

const POINTS_PATH := "res://assets/monsters/moc/wood_stag/spritesheets_v2/wood_stag_v2_points.json"

@export_group("Giai đoạn (Phase)")
@export var phase_libraries: Array[StringName] = [&"phase1", &"phase2", &"phase3"]

@export_group("Tỉ lệ đấu trường")
## Số liệu trong artifact tính theo đấu trường thử 60 px/m. Sprite trong game dùng pixel_size 0.0234375
## (1 m = 42,67 px) → đổi mét của artifact sang mét trong game: nhân 60 × 0.0234375 = 1,40625.
@export var arena_scale := 1.40625

@export_group("Chọn đòn")
## Id các đòn thường, theo thứ tự ưu tiên (gần → xa). Mọi đòn khác trong data.attacks là chiêu đặc biệt.
@export var basic_skill_ids: Array[StringName] = [&"MHB-01", &"MHB-02", &"MHB-03", &"MHB-04", &"MHB-05", &"MHB-06"]
## Nghỉ giữa 2 chiêu đặc biệt (giây) theo giai đoạn.
@export var special_gap: Array[float] = [1.5, 0.5, 0.25]
## Vào trận chờ chừng này giây mới được dùng chiêu đặc biệt đầu tiên.
@export var special_first_delay := 3.0

@export_group("VFX")
## pixel_size của sprite VFX MH-* = pixel_size thân boss × hệ số chiêu tự chọn (xem StagFx).
@export var vfx_pixel_size := 0.0234375
## Độ cao (m, tính từ chân) hiện số sát thương: boss cao nên đẩy lên quá ngực cho dễ đọc.
@export var damage_number_height := 3.5
## Hiệu ứng khi người chơi trúng đòn của boss (artifact: hurt() → mOnce('HIT', P.x, P.y, {oy:-34, flip})).
## ART-HIT = vòng xanh tỏa ra + tia sáng; để trống để tắt. Nhịp DoT (Độc, Ký Sinh) không hiện, như artifact.
@export var player_hit_fx := "ART-HIT"
@export var player_hit_fx_scale := 1.0
## Độ cao hiệu ứng so với chân người chơi, tính theo px artifact (oy = -34).
@export var player_hit_fx_height_px := 34.0

@export_group("Bị động Rễ lan")
## GĐ2 trở đi: cứ creep_interval giây một bụi rễ trồi dưới chân người chơi (StagRootCreep), kể cả khi
## boss đang ra đòn khác. Vào GĐ mới chờ creep_first_delay giây. Tắt khi AI dừng / đang chuyển GĐ.
@export var creep_enabled := true
@export var creep_min_phase := 1
@export var creep_interval := 4.0
@export var creep_first_delay := 2.0

@export_group("Bị động Lõi Hắc Tinh")
## GĐ3: cứ core_interval giây ngọc ngực gọi mưa sao + 3 gai rơi quanh người chơi (StagCoreFall), kể cả khi
## boss đang ra đòn khác. Vào GĐ mới chờ core_first_delay giây. Tắt khi AI dừng / đang chuyển GĐ.
@export var core_enabled := true
@export var core_min_phase := 2
@export var core_interval := 3.5
@export var core_first_delay := 2.0

@export_group("Âm thanh")
## Tiếng gầm gừ phát ngẫu nhiên trong trận (id cue SoundLibrary; trống = tắt), cứ mỗi
## grunt_interval_min…grunt_interval_max giây một lần. Im trong lúc chuyển GĐ.
@export var grunt_cue: StringName = &"stag_grunt"
@export var grunt_interval_min := 6.0
@export var grunt_interval_max := 12.0

@export_group("Bầu trời theo giai đoạn")
## Trời và thế giới tối dần theo GĐ (ScreenFX.set_phase_darkness), giữ suốt GĐ đó.
## GĐ1 → 2: bắt đầu tối lúc hươu bắt đầu biến hình. GĐ2 → 3: lúc mây bão kéo tới.
## Hạ hươu / về chỗ cũ / rời map thì sáng lại.
@export var phase_sky_enabled := true
## Mức tối nền của thế giới (mặt trời, ánh sáng môi trường, sprite) theo GĐ 1 / 2 / 3.
@export var phase_world_dim: Array[float] = [0.0, 0.38, 0.5]
## Mức tối bầu trời theo GĐ 1 / 2 / 3.
@export var phase_sky_dim: Array[float] = [0.0, 0.35, 0.7]
## Màu ám bầu trời theo GĐ 1 / 2 / 3 (trắng = không ám).
@export var phase_sky_tint: Array[Color] = [Color(1, 1, 1), Color(0.95, 0.6, 0.85), Color(0.6, 0.45, 0.95)]
## Thời gian tối dần khi sang GĐ mới / sáng lại khi kết thúc trận.
@export var phase_sky_fade := 3.0
@export var phase_sky_clear_fade := 3.0

@export_group("Chuyển giai đoạn")
## Tắt: tới mốc máu thì đổi sprite ngay, không có cảnh hắc hóa.
@export var phase_shift_enabled := true
## Mức tối thế giới (ScreenFX.dim_world) trong lúc hươu bị bóng tối lấn.
@export var phase_shift_dim := 0.55
## Hào quang tối quanh hươu sau khi vỡ vỏ giữ bao lâu (giây) rồi mờ dần.
@export var phase_shift_aura_time := 3.0
## Âm thanh cảnh hắc hóa GĐ1 → GĐ2 (id cue SoundLibrary; trống = bỏ tiếng đó):
## trúng đòn quyết định → boss khựng phase_shift_intro giây, nhạc nền nhỏ dần, phát shift_intro_cue →
## bắt đầu biến hình: shift_intro_cue nhỏ dần, phát shift_chaos_cue + shift_crunch_cue lách cách liên tục →
## vỡ vỏ: tắt chaos / crunch, phát shift_break_cue, nhạc nền to lại.
@export var phase_shift_intro := 2.0
@export var shift_music_db := -80.0
@export var shift_music_fade_out := 1.5
@export var shift_music_fade_in := 2.0
## Nhạc nền bắt đầu to lại sau khi vỡ vỏ bao lâu (giây).
@export var shift_music_return_delay := 0.8
@export var shift_intro_cue: StringName = &"stag_shift_intro"
## Tiếng gầm đau của hươu ngay lúc trúng đòn quyết định (cao độ chỉnh trong cue stag_shift_growl).
@export var shift_growl_cue: StringName = &"stag_shift_growl"
@export var shift_intro_fade := 1.0
@export var shift_chaos_cue: StringName = &"stag_shift_chaos"
@export var shift_crunch_cue: StringName = &"stag_shift_crunch"
## Khoảng cách ngẫu nhiên (giây) giữa 2 tiếng crunch trong lúc biến hình.
@export var shift_crunch_min := 0.12
@export var shift_crunch_max := 0.35
@export var shift_break_cue: StringName = &"stag_shift_glass_break"

@export_group("Chuyển GĐ3 (Hắc Tinh)")
## Cảnh GĐ2 → GĐ3 (preview "Mộc Hươu Hắc Tinh · chuyển GĐ3"): khuỵu ngã → trời tối, sét đánh quanh →
## bay lên, bóng tối quấn thành kén → lời thoại → kén nứt, vỡ lóa trắng → GĐ3 với aura bóng tối, mây đen giữ suốt GĐ3.
## Mức tối thế giới trong cảnh và suốt GĐ3.
@export var final_dim := 0.55
@export var final_dim_p3 := 0.5
## Mây đen kéo tới trong bao lâu, và độ dày còn lại suốt GĐ3 (0–1).
@export var final_cloud_in := 2.0
@export var final_cloud_p3 := 0.85
## Lúc trời bắt đầu tối (giây từ đầu cảnh, hươu đang gục).
@export var final_storm_at := 0.8
## Thời điểm sét giáng (giây, tính từ lúc bắt đầu cảnh); mỗi tia có vòng báo final_bolt_tele giây trước đó.
@export var final_bolt_times: Array[float] = [1.7, 2.1, 2.45, 2.8, 3.15, 3.6]
## Thứ tự các tia (0…) nhắm vào chỗ người chơi đứng lúc báo; các tia khác rơi ngẫu nhiên quanh boss.
@export var final_bolt_on_player: Array[int] = [5]
@export var final_bolt_tele := 0.55
## Bán kính trúng sét (m artifact) và sát thương (power, artifact 40 → 4).
@export var final_bolt_radius := 0.7
@export var final_bolt_power := 4.0
## Khoảng cách (m artifact) từ boss tới chỗ sét ngẫu nhiên.
@export var final_bolt_ring_min := 1.5
@export var final_bolt_ring_max := 4.0
## Hươu bay lên cao bao nhiêu (px texture thân) và nhấp nhô bao nhiêu khi lơ lửng.
@export var final_lift_px := 42.0
@export var final_bob_px := 5.0
@export var final_line_1 := "Ánh sáng của ngươi nuốt chửng bóng tối của ta…"
@export var final_line_2 := "AI QUYẾT ĐỊNH ĐIỀU ĐÓ?"
## Góc máy POV sau loạt sét: camera đứng sau lưng người chơi nhìn thẳng vào hươu.
## Chuyển góc sau tia sét cuối bao lâu, thời gian lia (lúc vào và lúc trả về).
@export var final_pov_delay := 0.7
@export var final_pov_tween := 1.4
## Khoảng cách (m) camera tới hươu (ít nhất = người chơi + final_pov_behind), độ cao camera,
## lệch ngang qua vai, độ cao điểm nhìn trên chân hươu. FOV giữ như camera game (25°) nên cần đứng xa.
@export var final_pov_dist := 26.0
@export var final_pov_behind := 5.0
@export var final_pov_height := 3.5
@export var final_pov_side := 2.0
@export var final_pov_look_height := 5.0
## Trong góc máy POV: tạm ẩn đá / vật cản (ô GridMap, MeshInstance3D) nằm giữa camera và hươu,
## trả lại sau khi camera lia về. Vật có đỉnh thấp hơn chân hươu + final_pov_hide_min_height (mặt đất) giữ nguyên.
@export var final_pov_hide_occluders := true
## Đấu trường có tường dây leo (lối vào): đặt camera góc POV ngay trong tường, lùi vào phía hươu
## final_pov_barrier_inset m, cao final_pov_height m. Tắt / map không có tường: camera sau lưng người chơi.
@export var final_pov_use_barrier := true
@export var final_pov_barrier_inset := 1.5
## FOV (độ) của góc máy POV, bằng camera game. Camera bị kéo vào gần (vì vách chắn) thì FOV tự mở rộng.
@export var final_pov_fov := 25.0
## Kéo camera vào trước vật có va chạm chắn đường nhìn, cách vật này chừng này m.
@export var final_pov_wall_gap := 1.0
## Bán kính (m) quanh đường nhìn camera → hươu: vật chạm vùng này thì bị ẩn.
@export var final_pov_hide_radius := 2.0
@export var final_pov_hide_min_height := 0.6
## Bỏ qua mesh rời quá lớn (địa hình, mặt nước…), cạnh dài nhất tính bằng m.
@export var final_pov_hide_max_size := 25.0
## Mở đầu cảnh: hươu gục → trời sáng lại trong final_relief_fade giây, final_relief_hold giây sau người chơi
## nói final_victory_timeline → bước lại gần hươu final_approach_dist m (dừng cách hươu ít nhất
## final_approach_min m, tối đa final_approach_time giây) → trời tối sầm, đất rung final_quake_amount trong
## final_quake_time giây, sấm sét; final_what_delay giây sau người chơi nói final_what_timeline.
@export var final_relief_fade := 1.5
@export var final_relief_hold := 1.4
@export var final_victory_timeline := "summit_08_victory"
@export var final_approach_dist := 2.5
@export var final_approach_min := 4.0
@export var final_approach_time := 1.5
@export var final_quake_amount := 3.0
@export var final_quake_time := 3.5
@export var final_what_delay := 0.9
@export var final_what_timeline := "summit_08_what"
## Thoại trong cảnh tự chạy (không bấm qua): chờ cố định + theo số ký tự sau khi chữ hiện hết.
@export var final_dialog_fixed_delay := 1.0
@export var final_dialog_char_delay := 0.035
## Từ lúc hươu bay lên tới lúc kén vỡ: nhạc nền căng thẳng (lặp) + tiếng oan hồn thì thầm (lặp).
## Lúc hiện "AI QUYẾT ĐỊNH ĐIỀU ĐÓ?": tiếng trống dồn (final_drum_cue, âm lượng chỉnh trong cue).
@export var final_tension_music: AudioStream = preload("res://assets/audio/final boss/tension_background.mp3")
@export var final_tension_db := 0.0
@export var final_tension_fade := 1.5
@export var final_whisper_cue: StringName = &"stag_final_whisper"
@export var final_drum_cue: StringName = &"stag_final_drum"
## Kén nứt → vỡ: trống taiko dồn liên tục, khoảng cách giữa 2 tiếng giảm dần final_taiko_gap_from →
## final_taiko_gap_to; đoạn nứt kéo dài thêm final_crack_extra giây (đất rung nhẹ) cho trống kịp dồn.
@export var final_taiko_cue: StringName = &"stag_final_taiko"
@export var final_taiko_gap_from := 0.5
@export var final_taiko_gap_to := 0.18
@export var final_crack_extra := 1.0
## Kén vỡ: tiếng nổ final_burst_cue + tiếng aura final_aura_cue; giữ góc máy final_burst_hold giây cho thấy
## hươu GĐ3 cùng aura bóng tối, rồi camera lia về (aura nhỏ dần trong final_aura_fade giây).
@export var final_burst_cue: StringName = &"stag_final_burst"
@export var final_aura_cue: StringName = &"stag_final_aura"
@export var final_burst_hold := 3.5
@export var final_aura_fade := 2.0
## Suốt GĐ3: tiếng aura lặp nhỏ quanh hươu (3D, bám theo hươu; âm lượng chỉnh trong cue). Trống = tắt.
@export var phase3_aura_loop_cue: StringName = &"stag_aura_loop"
## Màn đen câu 1: hiện sau khi kén bắt đầu quấn bao lâu và giữ bao lâu; kén dừng hình trong lúc đen.
@export var final_card1_at := 1.4
@export var final_card1_hold := 2.8
## Màn đen câu 2 (rung): giữ bao lâu trước khi quay lại cho kén nổ.
@export var final_card2_hold := 2.6
## Độ dày dải đen Letterbox (tỉ lệ chiều cao màn hình, giống LetterboxStep).
@export var final_letterbox_ratio := 0.12
## Người chơi không thể chết vì sét trong cảnh (máu tối thiểu 1).
@export var final_bolt_nonlethal := true
## Tiếng sấm mỗi tia sét của cảnh chuyển GĐ3 (id cue trong SoundLibrary; trống = im lặng).
@export var final_bolt_cue: StringName = &"thunder_close"
## Aura bóng tối quanh thân suốt GĐ3 (ART-AURA3B/F billboard + vòng ART-AURA3G dán đất): hệ số so với pixel_size thân.
@export var final_aura_scale := 1.17
## Tắt: GĐ3 không có mây đen / aura.
@export var final_storm := true

## SkillInstance đang chạy (WoodStagSkillBase), StagAttackState theo dõi.
var active_boss_skill: Node = null
## Map test: dừng AI (đứng yên, không tự ra đòn) và ép đòn kế tiếp.
var ai_paused := false
var _forced_attack: EnemyAttack = null

var _boss_fight_active := false
## Giai đoạn đang hiện trên sprite (bám theo phase sau khi cảnh chuyển GĐ vỡ vỏ).
var _visual_phase := 0
var _shift_pending := false
var _shifting := false
## Cảnh chuyển GĐ3: kén vỡ, Mộc Hươu GĐ3 hiện ra.
signal final_cocoon_burst
## Cảnh chuyển GĐ3 xong: hết giữ góc máy sau khi vỡ kén, aura đã nhỏ lại (SummitWoodStagController bật nhạc GĐ3 tại đây).
signal final_phase3_ready
var _shift_gen := 0
var _shift_nodes: Array[Node] = []
var _shift_min_health := 0.0
## Tiếng của cảnh hắc hóa đang phát (để nhỏ dần / tắt khi chuyển bước hoặc bị hủy).
var _shift_sfx: Array[Node] = []
var _shift_crunching := false
var _special_ready_at := 0.0
## Chiêu lao / nhảy dời boss: đi theo vận tốc ngang này tới khi clear_forced_move().
var _forced_move := false
var _forced_vel := Vector2.ZERO
## Mây đen (StagStormSky) và aura bóng tối GĐ3, giữ suốt GĐ3.
var _storm: StagStormSky = null
var _aura3: Array[Node] = []
## Cảnh chuyển GĐ3 đang khóa người chơi (để abort trả lại đúng).
var _final_cut_on := false
var _final_player: Node = null
var _final_player_min_hp := 0.0
var _final_pcam: PhantomCamera3D = null
## Thoại đang chạy trong cảnh chuyển GĐ3 (để dừng khi cảnh bị hủy) và thiết lập tự chạy chữ đã lưu.
var _final_dialog := ""
var _final_dialog_saved: Dictionary = {}
const FINAL_TENSION_KEY := &"wood_stag_final_tension"
var _taiko_on := false
## Tiếng aura lặp quanh hươu suốt GĐ3.
var _aura_sfx: AudioStreamPlayer3D = null
var _aura_check := 0.0
## Vật cản đang bị ẩn trong góc máy POV: [{gm, cell, item, orient}] và các node 3D đã tắt visible.
var _pov_hidden_cells: Array[Dictionary] = []
var _pov_hidden_nodes: Array[Node3D] = []
## FOV camera game trước góc máy POV (POV mở rộng FOV thì trả lại khi lia về).
var _pov_prev_fov := -1.0

static var _points: Dictionary = {}

func _ready() -> void:
	super._ready()
	alerted.connect(_on_alerted)
	EventBus.damage_dealt.connect(_on_damage_dealt)
	phase_changed.connect(_on_phase_changed)
	_visual_phase = phase
	_load_points()
	if sprite:
		sprite.texture_changed.connect(_sync_hit_flash_texture)
		_sync_hit_flash_texture()

func _exit_tree() -> void:
	cancel_active_skill()
	_restore_pov_occluders()
	if _sky_phase > 0:                     # rời map: trả trời sáng ngay
		_sky_phase = 0
		ScreenFX.clear_phase_darkness(0.0)
	_end_boss_fight()
	StagFxCache.release_phases(-1)

## Người chơi trúng đòn trực tiếp của boss: phát ART-HIT tại chỗ người chơi, luôn vẽ đè lên trên.
func _on_damage_dealt(target: Node, result: DamageResult) -> void:
	if player_hit_fx == "" or result == null or result.packet == null or result.amount <= 0.0:
		return
	if result.packet.source != self or result.packet.has_tag(&"dot"):
		return
	var t := target as Node3D
	if t == null or not t.is_in_group(Constants.Groups.PLAYER):
		return
	var pos := t.global_position + Vector3.UP * (player_hit_fx_height_px * 1.2 * vfx_pixel_size)
	var spr := StagFx.spawn_pooled(get_tree().current_scene, player_hit_fx, phase, pos,
			vfx_pixel_size * player_hit_fx_scale, randf() < 0.5)
	if spr:
		spr.no_depth_test = true
		spr.render_priority = 1

func _physics_process(delta: float) -> void:
	super._physics_process(delta)
	_keep_shift_pending()
	_update_creep(delta)
	_update_core(delta)
	_update_grunt(delta)
	_update_aura_sfx(delta)

var _grunt_timer := 0.0

func _update_grunt(delta: float) -> void:
	if grunt_cue == &"" or not _boss_fight_active or _shifting or _shift_pending:
		return
	if health and health.is_dead:
		return
	_grunt_timer -= delta
	if _grunt_timer <= 0.0:
		_grunt_timer = randf_range(grunt_interval_min, grunt_interval_max)
		AudioManager.play_follow(grunt_cue, self)

var _creep_timer := 0.0

func _update_creep(delta: float) -> void:
	if not creep_enabled or phase < creep_min_phase or _shifting or _shift_pending:
		_creep_timer = creep_first_delay
		return
	if ai_paused or (health and health.is_dead) or not has_valid_target():
		return
	_creep_timer -= delta
	if _creep_timer <= 0.0:
		_creep_timer = creep_interval
		debug_creep()

## Gọi một lần Rễ lan vào chỗ người chơi đang đứng (map test cũng gọi trực tiếp).
func debug_creep(player: Node3D = null) -> void:
	if player:
		target = player
	if has_valid_target() and not (health and health.is_dead):
		StagRootCreep.cast(self, target.global_position)

var _core_timer := 0.0

func _update_core(delta: float) -> void:
	if not core_enabled or phase < core_min_phase or _shifting or _shift_pending:
		_core_timer = core_first_delay
		return
	if ai_paused or (health and health.is_dead) or not has_valid_target():
		return
	_core_timer -= delta
	if _core_timer <= 0.0:
		_core_timer = core_interval
		debug_core()

## Gọi một lần Lõi Hắc Tinh vào chỗ người chơi đang đứng (map test cũng gọi trực tiếp).
func debug_core(player: Node3D = null) -> void:
	if player:
		target = player
	if has_valid_target() and not (health and health.is_dead):
		StagCoreFall.cast(self, target.global_position)

# =================== Animation đa Phase ===================

## Ghép tiền tố library theo phase (vd. "phase1/walk_down_right").
func resolve_animation(base: String, dir: String = direction) -> String:
	if anim_player == null or base == "":
		return ""
	var lib := _phase_library()
	var dirs: Array = [dir]
	dirs.append_array(DIAGONAL_FALLBACK.get(dir, []))
	var tried := {}
	var b := base
	while b != "" and not tried.has(b):
		tried[b] = true
		for d in dirs:
			var n := "%s/%s_%s" % [lib, b, d]
			if anim_player.has_animation(n):
				return n
		b = ANIM_FALLBACK.get(b, "")
	return super.resolve_animation(base, dir)

func _phase_library() -> StringName:
	return phase_libraries[clampi(visual_phase(), 0, phase_libraries.size() - 1)]

## Mỗi animation dùng một sheet riêng → shader phải đọc đúng sheet đang hiện, với đúng hàng bảng màu của nó.
## Hàng lấy theo tên sheet chứ không theo visual_phase(): lúc vừa đổi giai đoạn, sheet cũ còn hiện thêm một nhịp.
func _sync_hit_flash_texture() -> void:
	var mat := sprite.material_override as ShaderMaterial
	if mat == null or sprite.texture == null:
		return
	mat.set_shader_parameter("sprite_texture", sprite.texture)
	mat.set_shader_parameter("palette_row", palette_row_of(sprite.texture.resource_path))

## "…/wood_stag_v3_phase2_idle.png" → 1.
static func palette_row_of(path: String) -> int:
	return clampi(int(path.get_slice("_phase", 1).left(1)) - 1, 0, 2)

# =================== Điểm phát VFX ===================

static func _load_points() -> void:
	if not _points.is_empty():
		return
	var f := FileAccess.open(POINTS_PATH, FileAccess.READ)
	if f == null:
		push_warning("WoodStag: không đọc được %s" % POINTS_PATH)
		return
	var d: Variant = JSON.parse_string(f.get_as_text())
	if d is Dictionary:
		_points = d

## Tên animation gốc đang chạy (vd. "antler_swipe") và hướng, tách từ "phase1/antler_swipe_down".
func _current_base_and_dir() -> Array:
	var full := String(anim_player.current_animation) if anim_player else ""
	var slash := full.find("/")
	if slash >= 0:
		full = full.substr(slash + 1)
	for d in ["down_right", "down_left", "up_right", "up_left", "down", "up", "left", "right"]:
		if full.ends_with("_" + d):
			return [full.substr(0, full.length() - d.length() - 1), d]
	return ["idle", direction]

## Điểm px [x, y] (tính từ chân, x phải, y xuống) của kind = "mouth" | "crown" ở frame đang hiện.
func emit_point_px(kind: StringName) -> Vector2:
	var ph: Dictionary = _points.get("p%d" % (clampi(visual_phase(), 0, 2) + 1), {})
	var ba := _current_base_and_dir()
	var anims: Dictionary = ph.get("anims", {})
	var a: Dictionary = anims.get(ba[0], anims.get("idle", {}))
	var frames: Array = a.get("dirs", {}).get(ba[1], [])
	if frames.is_empty():
		return Vector2(0, -150)
	var p: Array = frames[clampi(_frame_in_pose(), 0, frames.size() - 1)]
	return Vector2(p[0], p[1]) if kind == &"mouth" else Vector2(p[2], p[3])

## Đang hiện khung thứ mấy của hướng này (0 = khung đầu animation). Không tính theo cột của sheet: sheet lớn được xếp lại
## lưới cho vừa điện thoại nên một hướng không còn nằm gọn một hàng. assigned_animation vẫn còn khi animation đã chạy hết.
func _frame_in_pose() -> int:
	if sprite == null or anim_player == null or not anim_player.has_animation(anim_player.assigned_animation):
		return 0
	var anim := anim_player.get_animation(anim_player.assigned_animation)
	var track := anim.find_track(^"Sprite3D:frame", Animation.TYPE_VALUE)
	return sprite.frame - int(anim.track_get_key_value(track, 0)) if track >= 0 else 0

## Vị trí thế giới của điểm phát: sprite billboard nên lệch theo trục phải / lên của camera.
func emit_point(kind: StringName) -> Vector3:
	return _px_to_world(emit_point_px(kind))

## Điểm phát cố định theo một tư thế: anim gốc base, hướng dir ("" = hướng anim đang chạy),
## frame -1 = frame cuối (tư thế giữ). Dùng khi cần điểm bắn đứng yên, không nhảy theo từng frame.
func emit_point_pose(kind: StringName, base: String, dir := "", frame := -1) -> Vector3:
	var ph: Dictionary = _points.get("p%d" % (clampi(visual_phase(), 0, 2) + 1), {})
	var anims: Dictionary = ph.get("anims", {})
	var a: Dictionary = anims.get(base, anims.get("idle", {}))
	if dir == "":
		dir = _current_base_and_dir()[1]
	var frames: Array = a.get("dirs", {}).get(dir, [])
	var px := Vector2(0, -150)
	if not frames.is_empty():
		var k := frames.size() - 1 if frame < 0 else clampi(frame, 0, frames.size() - 1)
		var p: Array = frames[k]
		px = Vector2(p[0], p[1]) if kind == &"mouth" else Vector2(p[2], p[3])
	return _px_to_world(px)

## Điểm px (tính từ chân sprite) → vị trí thế giới: sprite billboard nên lệch theo trục phải / lên của camera.
func _px_to_world(px: Vector2) -> Vector3:
	var ps := sprite.pixel_size if sprite else 0.0234375
	var right := Vector3.RIGHT
	var up := Vector3.UP
	var cam := get_viewport().get_camera_3d()
	if cam:
		right = cam.global_basis.x.normalized()
		up = cam.global_basis.y.normalized()
	var base := sprite.global_position if sprite else global_position
	return base + right * px.x * ps - up * px.y * ps

## Mét theo đấu trường thử của artifact → mét trong game.
func m(arena_m: float) -> float:
	return arena_m * arena_scale

# =================== Chọn đòn ===================

func pick_attack() -> EnemyAttack:
	if _shifting or _shift_pending:
		return null
	if _forced_attack:
		return _forced_attack
	if ai_paused:
		return null
	if skill_caster == null or data == null or not has_valid_target() or is_stunned():
		return null
	var dist := distance_to_target()
	var now := Time.get_ticks_msec() / 1000.0
	if now >= _special_ready_at:
		var pool: Array[EnemyAttack] = []
		var total := 0.0
		for a in data.attacks:
			if _usable(a, dist) and not _is_basic(a):
				pool.append(a)
				total += a.weight
		if not pool.is_empty():
			var roll := randf() * total
			for a in pool:
				roll -= a.weight
				if roll <= 0.0:
					return a
			return pool.back()
	for id in basic_skill_ids:
		var b := get_attack_by_skill_id(id)
		if _usable(b, dist):
			return b
	return null

func _usable(a: EnemyAttack, dist: float) -> bool:
	return a != null and a.skill != null and a.allowed_in_phase(phase) \
		and dist >= a.min_range and dist <= a.max_range \
		and skill_caster.get_cooldown_left(a.skill) <= 0.0

## Map test: tung ngay đòn thứ index trong data.attacks (bỏ qua hồi chiêu, tầm đánh).
func debug_cast(index: int, player: Node3D) -> void:
	if data == null or index < 0 or index >= data.attacks.size() or (health and health.is_dead):
		return
	if _shifting or _shift_pending:
		return
	var a := data.attacks[index]
	if player:
		target = player
	cancel_active_skill()
	if skill_caster and a.skill:
		skill_caster.start_cooldown(a.skill.id, 0.0)
	_forced_attack = a
	if fsm and fsm.states.has("attack"):
		fsm.change_state(fsm.states.chase)

## AI dừng: đứng tại chỗ (Chase vẫn quay mặt về người chơi).
func move_to_point(point: Vector3, arrive_distance := 0.3) -> bool:
	if ai_paused:
		stop_moving()
		return true
	return super.move_to_point(point, arrive_distance)

func _is_basic(a: EnemyAttack) -> bool:
	return a.skill != null and basic_skill_ids.has(a.skill.id)

func get_attack_by_skill_id(skill_id: StringName) -> EnemyAttack:
	if data == null:
		return null
	for a in data.attacks:
		if a and a.skill and a.skill.id == skill_id:
			return a
	return null

## StagAttackState gọi lúc bắt đầu cast: đòn ép (map test) đã được dùng.
func on_attack_started(attack: EnemyAttack) -> void:
	if attack == _forced_attack:
		_forced_attack = null

## StagAttackState gọi khi một đòn xong: chiêu đặc biệt thì bắt đầu khoảng nghỉ.
func on_attack_finished(attack: EnemyAttack) -> void:
	if attack and not _is_basic(attack):
		var gap: float = special_gap[clampi(phase, 0, special_gap.size() - 1)]
		_special_ready_at = Time.get_ticks_msec() / 1000.0 + gap

func cancel_active_skill() -> void:
	if active_boss_skill and is_instance_valid(active_boss_skill) \
			and active_boss_skill.has_method("cancel"):
		active_boss_skill.cancel()
	active_boss_skill = null

func set_forced_move(vel_xz: Vector2) -> void:
	_forced_move = true
	_forced_vel = vel_xz

func clear_forced_move() -> void:
	_forced_move = false
	_forced_vel = Vector2.ZERO
	stop_horizontal()

func is_forced_moving() -> bool:
	return _forced_move

func _update_movement(delta: float) -> void:
	if _forced_move:
		velocity.x = _forced_vel.x
		velocity.z = _forced_vel.y
	super._update_movement(delta)

# =================== Trận đấu ===================

func _on_alerted(new_target: Node3D) -> void:
	if new_target and new_target.is_in_group(Constants.Groups.PLAYER):
		_begin_boss_fight()

func _begin_boss_fight() -> void:
	if _boss_fight_active:
		return
	_boss_fight_active = true
	_special_ready_at = Time.get_ticks_msec() / 1000.0 + special_first_delay
	_register_suns()
	_grunt_timer = randf_range(grunt_interval_min * 0.5, grunt_interval_max * 0.5)
	# Mọi chiêu đặc biệt chờ special_first_delay như khi artifact bắt đầu giai đoạn.
	if skill_caster and data:
		for a in data.attacks:
			if a and a.skill and not _is_basic(a):
				skill_caster.start_cooldown(a.skill.id, special_first_delay)
	EventBus.boss_fight_started.emit(self)

func _end_boss_fight() -> void:
	_apply_phase_sky(0, phase_sky_clear_fade)
	if not _boss_fight_active:
		return
	_boss_fight_active = false
	EventBus.boss_fight_ended.emit(self)

# =================== Bầu trời theo giai đoạn ===================

## GĐ đang áp độ tối trời (0 = trời bình thường).
var _sky_phase := 0

func _apply_phase_sky(p: int, fade := -1.0) -> void:
	if not phase_sky_enabled:
		return
	p = clampi(p, 0, 2)
	if p == _sky_phase:
		return
	_sky_phase = p
	var f := phase_sky_fade if fade < 0.0 else fade
	if p == 0:
		ScreenFX.clear_phase_darkness(f)
		return
	ScreenFX.set_phase_darkness(_pick_f(phase_world_dim, p), _pick_f(phase_sky_dim, p),
			phase_sky_tint[p] if p < phase_sky_tint.size() else Color.WHITE, f)

static func _pick_f(arr: Array[float], i: int) -> float:
	return arr[clampi(i, 0, arr.size() - 1)] if not arr.is_empty() else 0.0

func reset_at_home() -> void:
	cancel_active_skill()
	abort_phase_shift()
	super.reset_at_home()
	_set_visual_phase(phase)
	_end_boss_fight()

func _on_died() -> void:
	cancel_active_skill()
	abort_phase_shift()
	_clear_phase3_env()
	clear_forced_move()
	super._on_died()
	_end_boss_fight()

# =================== Chuyển giai đoạn (hắc hóa GĐ1 → GĐ2) ===================
## Timeline khớp preview "Mộc Hươu hắc hóa · chuyển GĐ2" (preview 0.35 s = 0 ở đây):
##  0.00  trúng đòn: khựng 0.12 s, rung, bất tử, thế giới tối dần, sprite thân thay bằng ART-SHIFTBODY
##        (41 khung @15 fps: giãy loạn, bóng tối loang, vết nứt, xúc tu, tia tối)
##  0.70 / 1.20  2 nhịp tim (rung)   1.25 → 2.50  rung liên tục   2.50  dồn nén
##  2.70  vỡ vỏ: chớp trắng, rung mạnh, đổi sang sprite GĐ2 + enrage từ khung 4, mảnh vỏ ART-SHATTER,
##        sóng tối ART-DARKWAVE dán đất, hào quang ART-DARKAURA
##  3.37  hết enrage: hết bất tử, về đánh tiếp.

func visual_phase() -> int:
	return mini(phase, _visual_phase)

func is_phase_shifting() -> bool:
	return _shifting

## StagAttackState gọi: có cảnh chuyển GĐ đang chờ thì lấy và xóa cờ.
func consume_phase_shift() -> bool:
	if not _shift_pending:
		return false
	_shift_pending = false
	return true

func _on_phase_changed(_new_phase: int) -> void:
	if health and health.is_dead:
		return
	if not phase_shift_enabled:
		_set_visual_phase(phase)
		replay_animation()
		return
	_shift_pending = true
	if fsm and fsm.states.has("attack") and fsm.current_state != fsm.states.get("dead") \
			and fsm.current_state != fsm.states.get("attack"):
		fsm.change_state(fsm.states.attack)

func _set_visual_phase(p: int) -> void:
	_visual_phase = p
	StagFxCache.release_phases(p)             # VFX giai đoạn khác không dùng tới nữa
	_update_phase3_env()
	if not (health and health.is_dead):
		_apply_phase_sky(visual_phase())

## Gói điện thoại: cảnh chuyển GĐ3 dài khoảng 30 giây, nạp dần ảnh hiệu ứng GĐ3 trong lúc đó (66 ảnh, cách nhau WARM_GAP giây).
## Thả ảnh giai đoạn cũ trước, để hai bộ không cùng nằm trong bộ nhớ.
const WARM_GAP := 0.3

func _warm_final_fx(gen: int) -> void:
	if not MobileWeb.active():
		return
	StagFxCache.release_phases(2)
	while gen == _shift_gen and StagFxCache.warm_next(2):
		await get_tree().create_timer(WARM_GAP).timeout
		if not is_inside_tree():
			return

## Tụt mốc máu đúng nhịp vừa đánh xong: FSM còn ở Attack nhưng đã hẹn về Chase, _on_phase_changed không đổi được. Không hẹn lại
## thì boss đuổi mãi, không đánh, không chuyển giai đoạn (pick_attack không ra đòn khi còn chờ chuyển).
func _keep_shift_pending() -> void:
	if _shift_pending and fsm and fsm.states.has("attack") and not (health and health.is_dead) \
			and fsm.get_pending_state() != fsm.states.attack:
		fsm.change_state(fsm.states.attack)

## Cảnh hắc hóa. StagAttackState gọi (không await) rồi chờ is_phase_shifting() = false.
func play_phase_shift() -> void:
	_shift_gen += 1
	var gen := _shift_gen
	_shifting = true
	cancel_active_skill()
	clear_forced_move()
	stop_horizontal()
	_set_invulnerable(true)
	var to := phase
	var right := _shift_faces_right()
	var tag := "DR" if right else "DL"
	change_direction("down_right" if right else "down_left")
	var px := sprite.pixel_size if sprite else 0.03125
	if to >= 2:
		await _play_final_shift(gen, tag, px)
		return

	# ---- trúng đòn quyết định: khựng lại, nhạc nền nhỏ dần, tiếng nền biến hình ----
	if phase_shift_intro > 0.0:
		ScreenFX.hitstop(0.12)
		play_anim("idle")
		replay_animation()
	AudioManager.fade_music(shift_music_db, shift_music_fade_out)
	if shift_growl_cue != &"":
		AudioManager.play_follow(shift_growl_cue, self)
	var intro_sfx := _shift_play(shift_intro_cue)
	if phase_shift_intro > 0.0:
		if not await _shift_wait(phase_shift_intro, gen): return

	# ---- bắt đầu biến hình: tiếng nền nhỏ dần → hỗn loạn + crunch ----
	_shift_sfx_fade(intro_sfx, shift_intro_fade)
	_shift_play(shift_chaos_cue)
	_shift_crunch_loop(gen)
	ScreenFX.hitstop(0.12)
	ScreenFX.shake(4.0)
	_apply_phase_sky(to)                                  # trời bắt đầu tối sang mức GĐ mới
	ScreenFX.dim_world(phase_shift_dim, 1.6)
	var body := _shift_sprite("ART-SHIFTBODY-" + tag, px)
	if body and sprite:
		sprite.visible = false

	if not await _shift_wait(0.7, gen): return
	ScreenFX.shake(3.0)                                   # nhịp tim 1
	if not await _shift_wait(0.5, gen): return
	ScreenFX.shake(3.0)                                   # nhịp tim 2
	if not await _shift_wait(0.05, gen): return
	ScreenFX.rumble(2.0, 1.25)                            # tia tối lóe ra
	if not await _shift_wait(1.25, gen): return
	ScreenFX.rumble(5.0, 0.2)                             # dồn nén
	if not await _shift_wait(0.2, gen): return

	# ---- vỡ vỏ ----
	_stop_shift_sfx(0.3)
	_shift_play(shift_break_cue)
	_shift_music_return(gen)
	ScreenFX.flash(1.0, 0.25, Color(0.96, 0.92, 1.0))
	ScreenFX.shake(10.0)
	if is_instance_valid(body):
		body.queue_free()
	_set_visual_phase(to)
	if sprite:
		sprite.visible = true
	var world := get_tree().current_scene
	var feet := sprite.global_position if sprite else global_position
	var shards := StagFx.spawn(world, "ART-SHATTER-" + tag, 1, feet, px)
	if shards:
		shards.sorting_offset = 2.0
	_track_shift(shards)
	_track_shift(StagFx.spawn_ground(world, "ART-DARKWAVE", 1, global_position + Vector3.UP * 0.03, px))
	var aura := _shift_sprite("ART-DARKAURA-" + tag, px)
	if aura:
		aura.sorting_offset = -1.0
		StagFx.fade_out(aura, phase_shift_aura_time, 0.6)
	play_anim("enrage")
	replay_animation()
	await get_tree().physics_frame
	await get_tree().physics_frame
	if gen != _shift_gen:
		return
	if anim_player and anim_player.is_playing():
		anim_player.seek(4.0 / 12.0, true)                # bỏ đoạn khuỵu, vào thẳng nhịp chồm gầm
	_delayed_undim(gen)
	if not await _shift_wait(8.0 / 12.0, gen): return
	_set_invulnerable(false)
	_shifting = false

## Map test (F8): về GĐ1 như lúc mới vào trận.
func debug_reset_phase() -> void:
	abort_phase_shift()
	phase = 0
	if stats:
		stats.remove_by_source(&"enemy:phase")
	_set_visual_phase(0)
	replay_animation()

## Map test (F10): trừ máu xuống ngay dưới mốc EnemyPhase kế tiếp trong data.phases.
func debug_drop_to_next_phase() -> void:
	if data == null or health == null or phase >= data.phases.size() or _shifting:
		return
	var want := health.max_health * data.phases[phase].below_health_ratio - 1.0
	if health.current > want:
		health.take_damage(health.current - want, null)

## Hủy giữa chừng (về nhà, chết, rời state): dọn sprite tạm, hiện lại thân, hết bất tử.
func abort_phase_shift() -> void:
	_shift_pending = false
	if not _shifting:
		return
	_shift_gen += 1
	_shifting = false
	for n in _shift_nodes:
		if is_instance_valid(n):
			n.queue_free()
	_shift_nodes.clear()
	if sprite:
		sprite.visible = true
	_set_visual_phase(phase)
	_set_invulnerable(false)
	_final_cut_end()
	ScreenFX.undim(0.3)
	_stop_shift_sfx(0.3)
	AudioManager.fade_music(0.0, 1.0)

# ---- Âm thanh cảnh hắc hóa (2D: tiếng nền của cảnh, không nhỏ theo khoảng cách) ----

func _shift_play(id: StringName) -> Node:
	if id == &"" or AudioManager.library == null:
		return null
	var p := AudioManager.play_cue(AudioManager.library.get_cue(id))
	if p == null:
		return null
	p.set_meta(&"shift_t", p.get_meta(&"t", 0))
	_shift_sfx.append(p)
	return p

## Nhỏ dần rồi dừng. Player đã bị AudioManager tái dùng cho tiếng khác thì bỏ qua.
func _shift_sfx_fade(p: Node, fade: float) -> void:
	_shift_sfx.erase(p)
	if p == null or not is_instance_valid(p) or not p.get(&"playing"):
		return
	if int(p.get_meta(&"t", 0)) != int(p.get_meta(&"shift_t", -1)):
		return
	var old: Variant = p.get_meta(&"fade") if p.has_meta(&"fade") else null
	if old is Tween and (old as Tween).is_valid():
		(old as Tween).kill()
	var tw := p.create_tween()
	tw.tween_property(p, "volume_db", -80.0, maxf(fade, 0.01))
	tw.tween_callback(p.stop)
	p.set_meta(&"fade", tw)

func _stop_shift_sfx(fade: float) -> void:
	_shift_crunching = false
	for p in _shift_sfx.duplicate():
		_shift_sfx_fade(p, fade)
	_shift_sfx.clear()

## Tiếng crunch lách cách liên tục tới khi vỡ vỏ / bị hủy.
func _shift_crunch_loop(gen: int) -> void:
	if shift_crunch_cue == &"":
		return
	_shift_crunching = true
	while _shift_crunching and gen == _shift_gen and is_instance_valid(self):
		AudioManager.play_ui(shift_crunch_cue)
		await get_tree().create_timer(randf_range(shift_crunch_min, shift_crunch_max), false).timeout

func _shift_music_return(gen: int) -> void:
	await get_tree().create_timer(shift_music_return_delay, false).timeout
	if gen == _shift_gen:
		AudioManager.fade_music(0.0, shift_music_fade_in)

func _shift_wait(seconds: float, gen: int) -> bool:
	await get_tree().create_timer(seconds, false).timeout
	return gen == _shift_gen and is_instance_valid(self) and not (health and health.is_dead)

func _delayed_undim(gen: int) -> void:
	await get_tree().create_timer(1.0, false).timeout
	if gen == _shift_gen:
		ScreenFX.undim(1.2)

## Sprite tạm gắn vào boss, đặt đúng chỗ Sprite3D thân (chân trùng chân), cùng pixel_size.
func _shift_sprite(base: String, px: float) -> AnimatedSprite3D:
	var spr := StagFx.make(base, 1, px)
	if spr == null:
		return null
	add_child(spr)
	spr.position = sprite.position if sprite else Vector3.ZERO
	spr.play(&"play")
	_track_shift(spr)
	return spr

func _track_shift(n: Node) -> void:
	if n == null:
		return
	for i in range(_shift_nodes.size() - 1, -1, -1):
		if not is_instance_valid(_shift_nodes[i]):
			_shift_nodes.remove_at(i)
	_shift_nodes.append(n)

## Cảnh chuyển chỉ có 2 hướng (xuống-phải / xuống-trái): chọn theo người chơi đứng bên nào màn hình.
func _shift_faces_right() -> bool:
	if not has_valid_target():
		return true
	var cam := get_viewport().get_camera_3d()
	var r := cam.global_basis.x if cam else Vector3.RIGHT
	return (target.global_position - global_position).dot(r) >= 0.0

## Bất tử: không nhận đòn (tắt HurtArea3D) và giữ sàn máu phòng khi có đòn lọt qua.
func _set_invulnerable(on: bool) -> void:
	if hurt_area:
		hurt_area.set_deferred("monitorable", not on)
	if health:
		if on:
			_shift_min_health = health.min_health
			health.min_health = maxf(health.current, 1.0)
		else:
			health.min_health = _shift_min_health

# =================== Chuyển giai đoạn GĐ2 → GĐ3 (Hắc Tinh) ===================
## Cutscene: người chơi bị khóa đứng yên (không né được sét), HUD ẩn, dải đen Letterbox của CutsceneDirector.
## Timeline (giây tính từ lúc chạm mốc máu):
##  0.0  khựng, bất tử, khóa người chơi, Letterbox vào; thân = ART-KNEEL3 (gục xuống, 4 chân banh ngang)
##  +    trời sáng lại (final_relief_fade) · thoại "Mình làm được rồi" · người chơi bước lại gần hươu
##  +    trời tối sầm + sương, đất rung, sét final_bolt_times (mốc final_storm_at = lúc này) · thoại "Có chuyện gì…"
##  + final_pov_delay  camera lia (final_pov_tween) ra sau lưng người chơi, nhìn thẳng vào hươu
##  +    ART-FLOAT3 bay lên, chân thõng, nhạc căng thẳng + oan hồn thì thầm · +0.3 s kén quấn
##  (màn đen câu 2 kèm trống dồn; kén vỡ thì tắt nhạc căng thẳng / thì thầm)
##  + final_card1_at  panel đen + câu 1 (không gõ chữ); kén dừng hình, final_card1_hold giây sau quấn tiếp
##  +    kén quấn xong, loop; panel đen + "AI QUYẾT ĐỊNH ĐIỀU ĐÓ?" rung; kén nứt ngay trước khi quay lại
##  +    kén vỡ: chớp trắng, SHATTER3, GĐ3 + enrage, aura; 1 s sau camera lia về, hết cutscene.
func _play_final_shift(gen: int, tag: String, px: float) -> void:
	var world := get_tree().current_scene
	ScreenFX.hitstop(0.12)
	ScreenFX.shake(4.0)
	_final_cut_begin()
	var lift_root := Node3D.new()
	add_child(lift_root)
	lift_root.position = sprite.position if sprite else Vector3.ZERO
	_track_shift(lift_root)
	var body := StagFx.make("ART-KNEEL3-" + tag, 1, px)
	if body:
		body.sorting_offset = 0.5
		lift_root.add_child(body)
		body.play(&"play")
		if sprite:
			sprite.visible = false

	_warm_final_fx(gen)

	# ---- hươu gục: trời sáng lại, người chơi thở phào ----
	_apply_phase_sky(0, final_relief_fade)
	ScreenFX.undim(final_relief_fade)
	if not await _shift_wait(final_relief_hold, gen): return
	if not await _final_say(final_victory_timeline, gen): return
	# ---- người chơi bước lại gần hươu ----
	await _final_approach()
	if gen != _shift_gen or not is_instance_valid(self): return
	if not await _shift_wait(0.3, gen): return

	# ---- trời tối sầm, đất rung, sấm sét (hươu vẫn gục) ----
	if final_storm:
		_ensure_storm(0.0)
		_storm.set_density(1.0, final_cloud_in)
	_apply_phase_sky(2, 1.2)                              # trời tối hẳn sang mức GĐ3
	ScreenFX.dim_world(final_dim, 1.2)
	ScreenFX.shake(4.0)
	ScreenFX.rumble(final_quake_amount, final_quake_time)
	var text := StagCinematicText.create(world)
	_track_shift(text)
	# final_bolt_times tính từ đầu cảnh cũ: mốc final_storm_at = lúc trời tối (bây giờ).
	for i in final_bolt_times.size():
		_final_bolt(gen, i, maxf(final_bolt_times[i] - final_bolt_tele - final_storm_at, 0.0), px)
	var last_bolt := final_storm_at
	for t in final_bolt_times:
		last_bolt = maxf(last_bolt, t)
	var storm_t0 := Time.get_ticks_msec()
	if not await _shift_wait(final_what_delay, gen): return
	if not await _final_say(final_what_timeline, gen): return
	var since_storm := (Time.get_ticks_msec() - storm_t0) / 1000.0
	var rest := maxf(last_bolt + final_pov_delay - final_storm_at - since_storm, 0.0)
	if rest > 0.0 and not await _shift_wait(rest, gen): return
	# ---- chuyển góc máy: sau lưng người chơi nhìn vào hươu ----
	_final_pov_in()
	if not await _shift_wait(final_pov_tween + 0.3, gen): return
	# ---- bay lên, chân thõng; nhạc căng thẳng + oan hồn thì thầm ----
	_final_tension_in()
	if is_instance_valid(body):
		body.queue_free()
	body = StagFx.make("ART-FLOAT3-" + tag, 1, px)
	if body:
		body.sorting_offset = 0.5
		lift_root.add_child(body)
		body.play(&"play")
		var float_body := body
		var to_loop := func() -> void:
			if is_instance_valid(float_body):
				float_body.play(&"loop")
		body.animation_finished.connect(to_loop, CONNECT_ONE_SHOT)
	var base_y := lift_root.position.y
	var top_y := base_y + final_lift_px * px
	var tw := lift_root.create_tween()
	tw.tween_property(lift_root, "position:y", top_y, 2.0).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	var bob_amp := final_bob_px * px
	var start_bob := func() -> void:
		if not is_instance_valid(lift_root):
			return
		var bob := lift_root.create_tween().set_loops()
		bob.tween_property(lift_root, "position:y", top_y + bob_amp, 1.43).set_trans(Tween.TRANS_SINE)
		bob.tween_property(lift_root, "position:y", top_y - bob_amp, 1.43).set_trans(Tween.TRANS_SINE)
	tw.tween_callback(start_bob)

	if not await _shift_wait(0.3, gen): return            
	# ---- kén: lớp sau / lớp trước (vẽ ở nửa độ phân giải → px × 2) ----
	var coc_b := StagFx.make("ART-COCOONB", 2, px * 2.0)
	if coc_b:
		coc_b.sorting_offset = 0.0
		lift_root.add_child(coc_b)
		coc_b.play(&"play")
		coc_b.animation_finished.connect(coc_b.queue_free)
	var coc_f := StagFx.make("ART-COCOONF", 2, px * 2.0)
	if coc_f:
		coc_f.sorting_offset = 1.5
		lift_root.add_child(coc_f)
		coc_f.play(&"play")
		var cocoon_loop := func() -> void:
			if is_instance_valid(coc_f) and coc_f.animation == &"play":
				coc_f.play(&"loop")
		coc_f.animation_finished.connect(cocoon_loop)

	# ---- màn đen 1: câu 1, kén dừng hình ----
	var fade := 0.4
	if not await _shift_wait(final_card1_at, gen): return
	text.show_card(final_line_1, false, fade)
	if not await _shift_wait(fade, gen): return
	var wrap_nodes: Array = [body, coc_b, coc_f]
	_final_freeze(wrap_nodes, true)
	if not await _shift_wait(final_card1_hold, gen): return
	_final_freeze(wrap_nodes, false)
	text.hide_card(fade)
	# phần quấn kén còn lại (play 51 khung @12 = 4,25 s, tính từ lúc kén bắt đầu, đã chạy tới lúc đen hẳn)
	var wrap_left := maxf(4.25 - (final_card1_at + fade), 0.0)
	if not await _shift_wait(maxf(wrap_left - 1.0, 0.3), gen): return
	if is_instance_valid(body):
		body.create_tween().tween_property(body, "modulate:a", 0.0, 1.0)   # thân chìm hẳn vào kén
	if not await _shift_wait(2.2, gen): return

	# ---- màn đen 2: "AI QUYẾT ĐỊNH ĐIỀU ĐÓ?" rung ----
	text.show_card(final_line_2, true, 0.3)
	if final_drum_cue != &"":
		AudioManager.play_ui(final_drum_cue)
	if not await _shift_wait(final_card2_hold - 0.4, gen): return
	if is_instance_valid(coc_f):
		coc_f.play(&"crack")                              # nứt dưới màn đen, quay lại là thấy kén đang nứt
	ScreenFX.rumble(2.5, 1.6)
	_final_taiko_loop(gen, 0.4 + 0.7 + final_crack_extra + 0.5)
	if not await _shift_wait(0.4, gen): return
	text.hide_card(0.3)
	if final_crack_extra > 0.0:
		ScreenFX.rumble(2.0, final_crack_extra + 0.7)
	if not await _shift_wait(0.7 + final_crack_extra, gen): return
	ScreenFX.flash(0.35, 0.6, Color(0.95, 0.9, 1.0))
	ScreenFX.rumble(5.0, 0.6)
	if not await _shift_wait(0.5, gen): return

	# ---- vỡ kén, GĐ3 ----
	_final_tension_out(0.4)
	_taiko_on = false
	if final_burst_cue != &"":
		AudioManager.play_ui(final_burst_cue)
	_shift_play(final_aura_cue)                           # nhỏ dần khi hết cảnh (_final_cut_end)
	final_cocoon_burst.emit()
	ScreenFX.flash(1.0, 1.0, Color(1, 1, 1))
	ScreenFX.shake(10.0)
	var burst_at := lift_root.global_position
	lift_root.queue_free()
	_set_visual_phase(2)
	if sprite:
		sprite.visible = true
	var shards := StagFx.spawn(world, "ART-SHATTER3", 2, burst_at, px)
	if shards:
		shards.sorting_offset = 2.0
	_track_shift(StagFx.spawn_ground(world, "ART-DARKWAVE", 1, global_position + Vector3.UP * 0.03, px))
	if _storm:
		_storm.set_density(final_cloud_p3, 1.5)
	ScreenFX.dim_world(final_dim_p3, 1.5)
	text.finish(0.2)
	play_anim("enrage")
	replay_animation()
	if not await _shift_wait(final_burst_hold, gen): return   # giữ góc máy: hươu GĐ3 + aura
	_final_cut_end()                                      # aura lớn nhỏ dần…
	_ensure_aura_sfx(final_aura_fade)                     # …thành aura lặp nhỏ quanh hươu
	final_phase3_ready.emit()                             # rồi mới vào nhạc GĐ3
	if not await _shift_wait(final_pov_tween, gen): return     # chờ camera lia về rồi mới đánh tiếp
	_set_invulnerable(false)
	_shifting = false

## Người chơi nói một timeline giữa cảnh: chữ tự chạy, không bấm qua, không giữ thế giới (cảnh tự lo).
## DialogManager mở khóa điều khiển khi hết thoại → khóa lại. Trả false nếu cảnh đã bị hủy.
func _final_say(timeline: String, gen: int) -> bool:
	if timeline != "" and not DialogManager.is_running():
		var hold := DialogManager.hold_world_in_dialog
		DialogManager.hold_world_in_dialog = false       # chỉ đọc lúc start()
		DialogManager.start(timeline)
		DialogManager.hold_world_in_dialog = hold
		_final_dialog = timeline
		_final_dialog_auto(true)
		while is_instance_valid(self) and DialogManager.is_running() and DialogManager.current == timeline:
			await DialogManager.dialog_ended
		if not is_instance_valid(self):
			return false
		_final_dialog_auto(false)
		_final_dialog = ""
		if _final_cut_on and is_instance_valid(_final_player) and _final_player.has_method("set_controls_enabled"):
			_final_player.set_controls_enabled(false)
	return gen == _shift_gen and not (health and health.is_dead)

## Bật / tắt tự chạy chữ Dialogic (như DialogStep.auto_advance, allow_skip = false).
func _final_dialog_auto(on: bool) -> void:
	if not Dialogic.has_subsystem("Inputs"):
		return
	var inputs = Dialogic.Inputs
	var aa = inputs.auto_advance
	if on:
		if _final_dialog_saved.is_empty():
			_final_dialog_saved = {"fixed": aa.fixed_delay, "word": aa.per_word_delay, "char": aa.per_character_delay}
		aa.fixed_delay = final_dialog_fixed_delay
		aa.per_word_delay = 0.0
		aa.per_character_delay = final_dialog_char_delay
		aa.enabled_forced = true
		inputs.block_input(36000.0)
	elif not _final_dialog_saved.is_empty():
		aa.enabled_forced = false
		inputs.input_block_timer.stop()
		aa.fixed_delay = _final_dialog_saved.fixed
		aa.per_word_delay = _final_dialog_saved.word
		aa.per_character_delay = _final_dialog_saved.char
		_final_dialog_saved = {}

## Người chơi tự bước lại gần hươu (vẫn khóa bàn phím).
func _final_approach() -> void:
	var p := _final_player as Node3D
	if not is_instance_valid(p) or not p.has_method("walk_to_point") or final_approach_dist <= 0.0:
		return
	var v := global_position - p.global_position
	v.y = 0.0
	var d := v.length()
	var step := minf(final_approach_dist, d - final_approach_min)
	if d < 0.01 or step <= 0.2:
		return
	await p.walk_to_point(p.global_position + v / d * step, 0.55, final_approach_time, 0.2)

## Nhạc nền căng thẳng (đè lên nhạc, lặp) + tiếng oan hồn thì thầm (lặp) từ lúc hươu bay lên.
func _final_tension_in() -> void:
	if final_tension_music:
		AudioManager.push_music(FINAL_TENSION_KEY, WoodStagSkillBase._looping(final_tension_music),
				final_tension_db, final_tension_fade)
	var w := _shift_play(final_whisper_cue)
	if w:
		var st := WoodStagSkillBase._looping((w as AudioStreamPlayer).stream)
		if st != (w as AudioStreamPlayer).stream:
			(w as AudioStreamPlayer).stream = st
			(w as AudioStreamPlayer).play()

## Trống taiko dồn liên tục tới khi kén vỡ (_taiko_on = false). total: thời gian dự kiến để tính nhịp dồn.
func _final_taiko_loop(gen: int, total: float) -> void:
	if final_taiko_cue == &"":
		return
	_taiko_on = true
	var t := 0.0
	while _taiko_on and gen == _shift_gen and is_instance_valid(self):
		AudioManager.play_ui(final_taiko_cue)
		var gap := lerpf(final_taiko_gap_from, final_taiko_gap_to, clampf(t / maxf(total, 0.01), 0.0, 1.0))
		await get_tree().create_timer(gap, false).timeout
		t += gap

# ---- Tiếng aura lặp quanh hươu suốt GĐ3 ----

## Kiểm tra mỗi giây: GĐ3 (ngoài cảnh chuyển GĐ) mà tiếng aura chưa chạy / bị pool lấy mất thì phát lại.
func _update_aura_sfx(delta: float) -> void:
	_aura_check -= delta
	if _aura_check > 0.0:
		return
	_aura_check = 1.0
	if visual_phase() >= 2 and not _shifting and not (health and health.is_dead):
		_ensure_aura_sfx(0.6)

func _aura_sfx_alive() -> bool:
	return _aura_sfx != null and is_instance_valid(_aura_sfx) and _aura_sfx.playing \
		and int(_aura_sfx.get_meta(&"t", 0)) == int(_aura_sfx.get_meta(&"stag_t", -1))

func _ensure_aura_sfx(fade_in := 0.0) -> void:
	if phase3_aura_loop_cue == &"" or _aura_sfx_alive():
		return
	var p := AudioManager.play_at(phase3_aura_loop_cue, global_position)
	if p == null:
		return
	p.set_meta(&"follow", self)
	var st := WoodStagSkillBase._looping(p.stream)
	if st != p.stream:
		var pos := p.get_playback_position()
		p.stream = st
		p.play(pos)
	p.set_meta(&"stag_t", p.get_meta(&"t", 0))
	if fade_in > 0.0:
		var target := p.volume_db
		p.volume_db = -80.0
		var tw := p.create_tween()
		tw.tween_property(p, "volume_db", target, fade_in)
		p.set_meta(&"fade", tw)
	_aura_sfx = p

func _stop_aura_sfx(fade: float) -> void:
	if _aura_sfx_alive():
		WoodStagSkillBase._fade_stop(_aura_sfx, fade)
	_aura_sfx = null

func _final_tension_out(fade: float) -> void:
	AudioManager.pop_music(FINAL_TENSION_KEY, fade)
	_stop_shift_sfx(fade)

## Dừng / chạy tiếp các sprite của cảnh (dùng lúc panel đen che màn hình).
func _final_freeze(nodes: Array, on: bool) -> void:
	for n in nodes:
		if is_instance_valid(n) and n is AnimatedSprite3D:
			(n as AnimatedSprite3D).speed_scale = 0.0 if on else 1.0

## Vào cutscene: khóa điều khiển người chơi, ẩn HUD, Letterbox vào; sét không giết được người chơi.
func _final_cut_begin() -> void:
	if _final_cut_on:
		return
	_final_cut_on = true
	_final_player = get_tree().get_first_node_in_group(Constants.Groups.PLAYER)
	if _final_player and _final_player.has_method("set_controls_enabled"):
		_final_player.set_controls_enabled(false)
	var hp: HealthComponent = _final_player.get("health") if _final_player else null
	if hp and final_bolt_nonlethal:
		_final_player_min_hp = hp.min_health
		hp.min_health = maxf(hp.min_health, 1.0)
	CutsceneDirector.hide_hud(self)
	var hud := _find_hud()
	if hud:
		hud.set_gameplay_hud_hidden(true, 0.4)
	var lb := _letterbox()
	if lb:
		lb.show_bars(final_letterbox_ratio, 0.6)

## Hết cutscene (xong hoặc bị hủy): trả điều khiển, HUD, máu tối thiểu, thu Letterbox.
func _final_cut_end() -> void:
	if not _final_cut_on:
		return
	_final_cut_on = false
	if _final_dialog != "" and DialogManager.current == _final_dialog:
		DialogManager.stop()
	_final_dialog_auto(false)
	_final_dialog = ""
	_taiko_on = false
	_final_tension_out(final_aura_fade)
	if is_instance_valid(_final_player):
		if _final_player.has_method("set_controls_enabled") and not CutsceneDirector.is_playing():
			_final_player.set_controls_enabled(true)
		var hp: HealthComponent = _final_player.get("health")
		if hp and final_bolt_nonlethal:
			hp.min_health = _final_player_min_hp
	_final_player = null
	CutsceneDirector.show_hud(self)
	if not CutsceneDirector.is_hud_hidden():
		var hud := _find_hud()
		if hud:
			hud.set_gameplay_hud_hidden(false, 0.4)
	var lb := _letterbox()
	if lb:
		lb.hide_bars(0.6)
	_final_pov_out()

## Góc máy POV: PhantomCamera3D tạm đặt sau lưng người chơi (trên đường hươu → người chơi), nhìn vào hươu.
func _final_pov_in() -> void:
	if _final_pcam != null:
		return
	var p := _final_player as Node3D
	var me := global_position
	var dir := Vector3.BACK
	var pd := 0.0
	if is_instance_valid(p):
		var v := p.global_position - me
		v.y = 0.0
		pd = v.length()
		if pd > 0.1:
			dir = v / pd
	var dist := maxf(final_pov_dist, pd + final_pov_behind)
	var side := dir.cross(Vector3.UP).normalized()
	var cam_pos := me + dir * dist + side * final_pov_side + Vector3.UP * final_pov_height
	var look := me + Vector3.UP * final_pov_look_height
	# Đấu trường đỉnh núi: đặt camera ngay trong tường dây leo (lối vào), nhìn thẳng vào hươu —
	# chỗ này luôn trống (lối người chơi đi vào), không có đá chắn như sau lưng người chơi.
	var bar := _pov_barrier()
	if final_pov_use_barrier and bar:
		var to_boss := me - bar.global_position
		to_boss.y = 0.0
		var bl := to_boss.length()
		if bl > final_pov_barrier_inset + 4.0:
			cam_pos = bar.global_position + to_boss / bl * final_pov_barrier_inset
			cam_pos.y = me.y + final_pov_height
	# Có vách / đá có va chạm chắn giữa hươu và camera: kéo camera vào trước vật đó.
	cam_pos = _pov_safe_cam(look, cam_pos)
	# Camera đứng gần hơn final_pov_dist thì mở rộng FOV để khung hình vẫn đủ rộng như khi đứng xa.
	var fov := final_pov_fov
	var d1 := maxf(look.distance_to(cam_pos), 1.0)
	if d1 < final_pov_dist:
		fov = clampf(rad_to_deg(2.0 * atan(tan(deg_to_rad(final_pov_fov) * 0.5) * final_pov_dist / d1)),
				final_pov_fov, 70.0)
	var pcam := PhantomCamera3D.new()
	# Chỉ đổi FOV khi camera phải kéo vào gần; các thông số khác giữ đúng camera game.
	var game_cam := get_viewport().get_camera_3d()
	_pov_prev_fov = game_cam.fov if game_cam else final_pov_fov
	if game_cam and absf(fov - game_cam.fov) > 0.1:
		var cres := Camera3DResource.new()
		cres.cull_mask = game_cam.cull_mask
		cres.h_offset = game_cam.h_offset
		cres.v_offset = game_cam.v_offset
		cres.near = game_cam.near
		cres.far = game_cam.far
		cres.fov = fov
		pcam.camera_3d_resource = cres
	var tr := PhantomCameraTween.new()
	tr.duration = final_pov_tween
	tr.transition = PhantomCameraTween.TransitionType.SINE
	tr.ease = PhantomCameraTween.EaseType.EASE_IN_OUT
	pcam.tween_resource = tr
	get_tree().current_scene.add_child(pcam)
	pcam.look_at_from_position(cam_pos, look, Vector3.UP)
	_final_pcam = pcam
	CutsceneDirector.focus_camera(pcam)
	if final_pov_hide_occluders:
		_hide_pov_occluders(cam_pos, [look, me + Vector3.UP * 1.0])

## Tường dây leo của đấu trường (SummitWoodStagController.barrier). Map test không có thì null.
func _pov_barrier() -> Node3D:
	var ctrl := get_tree().get_first_node_in_group(&"moc_summit_controller")
	if ctrl == null:
		return null
	var b: Variant = ctrl.get("barrier")
	return b as Node3D if b is Node3D and is_instance_valid(b) else null

## Bắn tia từ điểm nhìn trên hươu về phía camera: chạm vật có va chạm (trừ hươu / người chơi) thì trả điểm
## trước chỗ chạm final_pov_wall_gap m. Không chạm gì thì trả nguyên want.
func _pov_safe_cam(look: Vector3, want: Vector3) -> Vector3:
	var space := get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(look, want)
	var ex: Array[RID] = [get_rid()]
	var p := _final_player as CollisionObject3D
	if p:
		ex.append(p.get_rid())
	q.exclude = ex
	var hit := space.intersect_ray(q)
	if hit.is_empty():
		return want
	var pos: Vector3 = hit.position
	var back := (look - want).normalized()
	return pos + back * final_pov_wall_gap

## Trả camera về camera bám người chơi (lia theo tween của camera đó), rồi xóa camera tạm.
func _final_pov_out() -> void:
	if _final_pcam == null:
		return
	var pcam := _final_pcam
	_final_pcam = null
	if is_instance_valid(pcam):
		var widened := pcam.camera_3d_resource != null
		CutsceneDirector.release_camera()
		get_tree().create_timer(final_pov_tween + 1.0).timeout.connect(pcam.queue_free)
		# PhantomCamera không tự trả FOV khi về camera không có Camera3DResource: tự lia lại.
		var cam := get_viewport().get_camera_3d()
		if widened and cam and _pov_prev_fov > 0.0:
			cam.create_tween().tween_property(cam, "fov", _pov_prev_fov, final_pov_tween) \
				.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	# Camera lia về góc trên cao xong thì hiện lại đá (giữa chừng vẫn còn thấp, đá có thể che).
	if not _pov_hidden_cells.is_empty() or not _pov_hidden_nodes.is_empty():
		get_tree().create_timer(final_pov_tween, false).timeout.connect(_restore_pov_occluders)

## Mặt trời của map vào group "sun" để ScreenFX làm tối theo GĐ (map test chưa gắn group).
func _register_suns() -> void:
	var scene := get_tree().current_scene
	if scene == null:
		return
	for n in scene.find_children("*", "DirectionalLight3D", true, false):
		if not n.is_in_group(ScreenFX.SUN_GROUP):
			n.add_to_group(ScreenFX.SUN_GROUP)

# ---- Ẩn vật cản trong góc máy POV ----

## Ẩn ô GridMap và MeshInstance3D chắn các đường nhìn từ cam tới từng điểm trong targets.
func _hide_pov_occluders(cam: Vector3, targets: Array) -> void:
	_restore_pov_occluders()
	var scene := get_tree().current_scene
	if scene == null:
		return
	var segs: Array = []
	for t in targets:
		segs.append([cam, t as Vector3])
	var r := final_pov_hide_radius
	var floor_y := global_position.y + final_pov_hide_min_height
	# Khung bao cả các đường nhìn (lọc nhanh trước khi tính AABB từng vật).
	var box := AABB(cam, Vector3.ZERO)
	for t in targets:
		box = box.expand(t as Vector3)
	box = box.grow(r + 4.0)
	var player := _final_player as Node
	for n in scene.find_children("*", "GridMap", true, false):
		var gm := n as GridMap
		if gm.mesh_library == null or not gm.visible:
			continue
		var gx := gm.global_transform
		for cell: Vector3i in gm.get_used_cells():
			var center := gx * gm.map_to_local(cell)
			if not box.has_point(center):
				continue
			var item := gm.get_cell_item(cell)
			var mesh := gm.mesh_library.get_item_mesh(item)
			if mesh == null:
				continue
			var orient := gm.get_cell_item_orientation(cell)
			var xf := gx * Transform3D(gm.get_basis_with_orthogonal_index(orient).scaled(Vector3.ONE * gm.cell_scale),
					gm.map_to_local(cell)) * gm.mesh_library.get_item_mesh_transform(item)
			var aabb := xf * mesh.get_aabb()
			if aabb.end.y < floor_y or not _aabb_hits_segs(aabb, segs, r):
				continue
			_pov_hidden_cells.append({"gm": gm, "cell": cell, "item": item, "orient": orient})
	for cell_info in _pov_hidden_cells:
		(cell_info.gm as GridMap).set_cell_item(cell_info.cell, GridMap.INVALID_CELL_ITEM)
	for n in scene.find_children("*", "GeometryInstance3D", true, false):
		if not (n is MeshInstance3D or n is MultiMeshInstance3D or n is CSGShape3D):
			continue
		var mi := n as GeometryInstance3D
		if not mi.is_visible_in_tree():
			continue
		if is_ancestor_of(mi) or (player and (player == mi or player.is_ancestor_of(mi))):
			continue
		if _storm and is_instance_valid(_storm) and _storm.is_ancestor_of(mi):
			continue                                      # sương / mây của GĐ3
		var aabb := mi.global_transform * mi.get_aabb()
		if aabb.get_longest_axis_size() > final_pov_hide_max_size or not box.intersects(aabb):
			continue
		if aabb.end.y < floor_y or not _aabb_hits_segs(aabb, segs, r):
			continue
		mi.visible = false
		_pov_hidden_nodes.append(mi)
	print("[WoodStag] POV: ẩn %d ô GridMap, %d mesh" % [_pov_hidden_cells.size(), _pov_hidden_nodes.size()])

static func _aabb_hits_segs(aabb: AABB, segs: Array, r: float) -> bool:
	var g := aabb.grow(r)
	for sg in segs:
		var a: Vector3 = sg[0]
		var b: Vector3 = sg[1]
		var steps := maxi(int(a.distance_to(b) / 0.75), 1)
		for i in steps + 1:
			if g.has_point(a.lerp(b, float(i) / steps)):
				return true
	return false

## Hiện lại mọi vật đã ẩn (gọi khi camera lia về / cảnh bị hủy / boss rời map).
func _restore_pov_occluders() -> void:
	for c in _pov_hidden_cells:
		var gm := c.gm as GridMap
		if is_instance_valid(gm) and gm.get_cell_item(c.cell) == GridMap.INVALID_CELL_ITEM:
			gm.set_cell_item(c.cell, c.item, c.orient)
	_pov_hidden_cells.clear()
	for mi in _pov_hidden_nodes:
		if is_instance_valid(mi):
			mi.visible = true
	_pov_hidden_nodes.clear()

## Letterbox dùng chung của CutsceneDirector (giống LetterboxStep: chưa có thì tạo).
func _letterbox() -> Letterbox:
	var lb := CutsceneDirector.get_node_or_null("Letterbox") as Letterbox
	if lb == null:
		lb = Letterbox.new()
		lb.name = "Letterbox"
		CutsceneDirector.add_child(lb)
	return lb

func _find_hud() -> TWFHud:
	var scene := get_tree().current_scene
	if scene == null:
		return null
	for n in scene.find_children("*", "CanvasLayer", true, false):
		if n is TWFHud:
			return n
	return null

## Một tia sét của cảnh chuyển GĐ3: vòng báo → sét (ART-BOLT3) + vết cháy dán đất (ART-BOLTG3), chớp mây,
## gây sát thương như đòn thường của boss.
func _final_bolt(gen: int, index: int, delay: float, px: float) -> void:
	if delay > 0.0 and not await _shift_wait(delay, gen):
		return
	var world := get_tree().current_scene
	var pos := global_position
	if index in final_bolt_on_player and has_valid_target():
		pos = Vector3(target.global_position.x, global_position.y, target.global_position.z)
	else:
		var a := randf() * TAU
		pos += Vector3(cos(a), 0.0, sin(a)) * m(randf_range(final_bolt_ring_min, final_bolt_ring_max))
	var mk := StagMarker.new()
	world.add_child(mk)
	mk.ring(pos, m(final_bolt_radius), StagMarker.phase_color(2), final_bolt_tele)
	if not await _shift_wait(final_bolt_tele, gen):
		return
	var bolt := StagFx.spawn(world, "ART-BOLT3", 2, pos, px, randf() < 0.5)
	if bolt:
		bolt.no_depth_test = true
		bolt.render_priority = 1
	StagFx.spawn_ground_pooled(world, "ART-BOLTG3", 2, pos, px)
	if final_bolt_cue != &"":
		AudioManager.play_at(final_bolt_cue, pos)
	ScreenFX.flash(0.22, 0.25, Color(0.91, 0.84, 1.0))
	ScreenFX.shake(4.0)
	if _storm:
		_storm.flash(1.0, 0.3)
	var b := AreaBlast.new()
	b.source = self
	b.skill_id = &"MHT-03"
	b.element = 2
	b.power = final_bolt_power
	b.radius = m(final_bolt_radius)
	b.secondary_ratio = 1.0
	b.mask = target_hurt_mask
	b.knockback = 0.0
	b.knockback_origin = pos
	b.detonate(self, Vector3(pos.x, global_position.y + WoodStagSkillBase.CHEST, pos.z))

func _ensure_storm(density := -1.0) -> void:
	if not final_storm:
		return
	if _storm == null or not is_instance_valid(_storm):
		_storm = StagStormSky.create(self)
		if density >= 0.0:
			_storm.set_density(density, 0.01)
		else:
			_storm.set_density(final_cloud_p3, 1.5)

## GĐ3 (sprite đã sang GĐ3): giữ mây đen + aura bóng tối; về GĐ thấp hơn thì dọn.
func _update_phase3_env() -> void:
	if visual_phase() >= 2 and not (health and health.is_dead):
		_ensure_storm()
		if _aura3.is_empty() and final_storm and sprite:
			var px := sprite.pixel_size * final_aura_scale
			for code in ["ART-AURA3B", "ART-AURA3F"]:
				var a := StagFx.make(code, 2, px)
				if a == null:
					continue
				a.sorting_offset = -0.5 if code.ends_with("B") else 1.5
				add_child(a)
				a.position = sprite.position
				a.modulate.a = 0.0
				a.play(&"play")
				a.create_tween().tween_property(a, "modulate:a", 1.0, 0.8)
				_aura3.append(a)
			# vòng bóng tối dưới chân: vẽ từ trên xuống, dán phẳng xuống đất (không billboard)
			var g := StagFx.make("ART-AURA3G", 2, px)
			if g:
				g.billboard = BaseMaterial3D.BILLBOARD_DISABLED
				g.sorting_offset = -1.0
				add_child(g)
				g.global_basis = Basis(Vector3.RIGHT, -PI * 0.5)
				g.position = Vector3(0.0, 0.03, 0.0)
				g.modulate.a = 0.0
				g.play(&"play")
				g.create_tween().tween_property(g, "modulate:a", 1.0, 0.8)
				_aura3.append(g)
	elif _shifting and phase >= 2:
		pass   # đang trong cảnh chuyển GĐ3: mây do cảnh điều khiển
	else:
		_clear_phase3_env()

func _clear_phase3_env() -> void:
	_stop_aura_sfx(1.2)
	for a in _aura3:
		if is_instance_valid(a):
			StagFx.fade_out(a as Node3D, 0.6, 0.6)
	_aura3.clear()
	if _storm and is_instance_valid(_storm):
		_storm.stop(1.5)
		ScreenFX.undim(1.5)
	_storm = null
