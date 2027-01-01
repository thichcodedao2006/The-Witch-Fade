## Âm thanh toàn game (Autoload "AudioManager").
## - Nhạc nền: 2 player thay nhau để chuyển bài mượt. Nhạc tạm (boss, vùng) xếp chồng lên nhạc khu.
## - Âm môi trường: một lớp riêng (2D), đổi theo khu (AreaAudio).
## - Hiệu ứng: pool AudioStreamPlayer (UI, không vị trí) và AudioStreamPlayer3D (trong thế giới,
##   nhỏ dần theo khoảng cách tới Player).
## - Tai nghe 3D đặt tại Player, xoay theo camera (camera cách Player ~42 m, nghe từ camera thì tiếng nào cũng nhỏ).
## Âm lượng từng bus (Music / SFX / Voice) do TWFSettings quản lý.
##
## Dùng:  AudioManager.play_ui(&"ui_click")
##        AudioManager.play_at(&"chest_open", global_position)
##        AudioManager.play_follow(&"bee_buzz", self)          # tiếng bám theo vật đang di chuyển
##        AudioManager.push_music(&"cutscene", stream) / pop_music(&"cutscene")
extends Node

const LIBRARY_PATH := "res://resources/audio/sound_library.tres"
const POOL_2D := 12
const POOL_3D := 24
const DEFAULT_FADE := 1.5
const LISTENER_HEIGHT := 1.5
## Nhân chung cho unit_size và max_distance của MỌI cue 3D (chỉnh một chỗ cho cả game).
## 2.0: tiếng ở mép màn hình (~17 m) chỉ nhỏ đi ~3 dB thay vì ~9 dB.
const DISTANCE_SCALE := 2.0
## Lọc bớt âm cao theo khoảng cách của Godot (mặc định -24 dB làm tiếng vút / nổ bị bí, nghe như ở xa).
## 0 = tắt hẳn.
const DISTANCE_MUFFLE_DB := -6.0
## Độ lệch trái/phải theo vị trí (mặc định 1 = lệch hẳn một bên). 0.5: vẫn biết hướng mà không bị hụt tai.
const PANNING_STRENGTH := 0.5
## Trần âm lượng của tiếng 3D (mặc định Godot = 3 dB, cue đặt volume_db cao hơn sẽ bị chặn).
const MAX_3D_DB := 6.0
const DUCK_PAUSED := -10.0                   # hạ nhạc khi tạm dừng
const DUCK_DIALOGUE := -6.0                  # hạ nhạc khi hội thoại
const DUCK_TIME := 0.35

const HIT_BY_ELEMENT := {
	Constants.Element.KIM: &"hit_kim",
	Constants.Element.MOC: &"hit_moc",
	Constants.Element.THUY: &"hit_thuy",
	Constants.Element.HOA: &"hit_hoa",
	Constants.Element.THO: &"hit_tho",
}

var library: SoundLibrary

var _music: Array[AudioStreamPlayer] = []
var _music_idx := 0
var _music_stream: AudioStream
var _area_music: AudioStream
var _area_music_db := 0.0
var _overrides: Array[Dictionary] = []      # [{key, stream, db}], phần tử cuối = đang phát
## Âm môi trường: nhiều lớp chồng nhau (vd. lớp 0 côn trùng, lớp 1 chim hót).
const AMBIENCE_LAYERS := 2
var _ambience: Array[AudioStreamPlayer] = []
var _ambience_stream: Array[AudioStream] = []
var _duck_fx: AudioEffectAmplify
var _duck_tween: Tween
## Hạ nhạc tạm theo cảnh (fade_music), tách riêng với hạ nhạc lúc pause / hội thoại.
var _scene_fade_fx: AudioEffectAmplify
var _scene_fade_tween: Tween

var _pool_2d: Array[AudioStreamPlayer] = []
var _pool_3d: Array[AudioStreamPlayer3D] = []
var _dialog_voice: AudioStreamPlayer
var _dialog_voice_streams: Dictionary = {}  # AudioStream -> bản sao đã bật loop
var _last_time: Dictionary = {}             # SoundCue -> giây
var _listener: AudioListener3D
var _player: Node3D

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	TWFSettings.ensure_loaded(get_tree())     # tạo bus Music / SFX / Voice trước khi gán
	if ResourceLoader.exists(LIBRARY_PATH):
		library = load(LIBRARY_PATH) as SoundLibrary
	for i in 2:
		var m := AudioStreamPlayer.new()
		m.name = "Music%d" % i
		m.bus = "Music"
		m.volume_db = -80.0
		add_child(m)
		_music.append(m)
	for i in AMBIENCE_LAYERS:
		var a := AudioStreamPlayer.new()
		a.name = "Ambience%d" % i
		a.bus = "SFX"
		a.volume_db = -80.0
		add_child(a)
		_ambience.append(a)
		_ambience_stream.append(null)
	for i in POOL_2D:
		var p := AudioStreamPlayer.new()
		add_child(p)
		_pool_2d.append(p)
	for i in POOL_3D:
		var p3 := AudioStreamPlayer3D.new()
		p3.process_mode = Node.PROCESS_MODE_PAUSABLE   # pause game → tiếng trong thế giới dừng theo
		p3.attenuation_filter_db = DISTANCE_MUFFLE_DB
		p3.panning_strength = PANNING_STRENGTH
		p3.max_db = MAX_3D_DB
		add_child(p3)
		_pool_3d.append(p3)
	_dialog_voice = AudioStreamPlayer.new()
	_dialog_voice.name = "DialogVoice"
	_dialog_voice.bus = "Voice"
	_dialog_voice.volume_db = -80.0
	add_child(_dialog_voice)
	_listener = AudioListener3D.new()
	add_child(_listener)
	_setup_duck()

	EventBus.game_state_changed.connect(_on_game_state_changed)
	EventBus.boss_fight_started.connect(_on_boss_started)
	EventBus.boss_fight_ended.connect(_on_boss_ended)
	EventBus.damage_dealt.connect(_on_damage_dealt)
	EventBus.entity_died.connect(_on_entity_died)
	EventBus.skill_cast.connect(_on_skill_cast)

func _process(_delta: float) -> void:
	_update_listener()
	_update_followers()

# ======================= Nhạc nền =======================

## Nhạc của khu vực (AreaAudio gọi). Cùng bài thì phát tiếp, không chạy lại từ đầu
## (đi wood ↔ tổ ong, hồi sinh, load lại khu không bị giật nhạc).
func set_area_music(stream: AudioStream, volume_db := 0.0, fade := DEFAULT_FADE) -> void:
	_area_music = stream
	_area_music_db = volume_db
	if _overrides.is_empty():
		_switch_music(stream, volume_db, fade)

## Dùng cho Main Menu, màn hình không có AreaAudio.
func play_music(stream: AudioStream, volume_db := 0.0, fade := DEFAULT_FADE) -> void:
	set_area_music(stream, volume_db, fade)

func stop_music(fade := DEFAULT_FADE) -> void:
	_overrides.clear()
	set_area_music(null, 0.0, fade)

## Rời gameplay (về Main Menu): tắt sạch tiếng của thế giới — nhạc khu + nhạc đè (boss, cutscene),
## âm môi trường, mọi SFX 2D/3D đang kêu, voice hội thoại. Nhạc menu do Main Menu tự bật sau đó.
func stop_world_audio(fade := 0.5) -> void:
	stop_music(fade)
	for i in AMBIENCE_LAYERS:
		set_ambience(null, 0.0, fade, i)
	for p in _pool_3d:
		if p.playing:
			p.remove_meta(&"follow")
			_fade(p, -80.0, fade, true)
	for p in _pool_2d:
		if p.playing:
			_fade(p, -80.0, fade, true)
	stop_dialog_voice(fade)

## Nhạc tạm đè lên nhạc khu (boss, vùng đặc biệt, cutscene). key để gỡ đúng cái.
func push_music(key: StringName, stream: AudioStream, volume_db := 0.0, fade := 1.0) -> void:
	_remove_override(key)
	_overrides.append({"key": key, "stream": stream, "db": volume_db})
	_switch_music(stream, volume_db, fade)

func pop_music(key: StringName, fade := DEFAULT_FADE) -> void:
	if not _remove_override(key):
		return
	if _overrides.is_empty():
		_switch_music(_area_music, _area_music_db, fade)
	else:
		var top: Dictionary = _overrides.back()
		_switch_music(top.stream, top.db, fade)

func _remove_override(key: StringName) -> bool:
	for i in range(_overrides.size() - 1, -1, -1):
		if _overrides[i].key == key:
			_overrides.remove_at(i)
			return true
	return false

func _switch_music(stream: AudioStream, volume_db: float, fade: float) -> void:
	var cur := _music[_music_idx]
	if stream != null and stream == _music_stream and cur.playing:
		_fade(cur, volume_db, fade)            # cùng bài: chỉ chỉnh âm lượng
		return
	_music_stream = stream
	if cur.playing:
		_fade(cur, -80.0, fade, true)
	if stream == null:
		return
	_music_idx = 1 - _music_idx
	var nxt := _music[_music_idx]
	nxt.stream = stream
	nxt.volume_db = -80.0
	nxt.play()
	_fade(nxt, volume_db, fade)

# ======================= Âm môi trường =======================

func set_ambience(stream: AudioStream, volume_db := -6.0, fade := DEFAULT_FADE, layer := 0) -> void:
	layer = clampi(layer, 0, AMBIENCE_LAYERS - 1)
	var p := _ambience[layer]
	if stream != null and stream == _ambience_stream[layer] and p.playing:
		_fade(p, volume_db, fade)
		return
	_ambience_stream[layer] = stream
	var tw: Tween = _fade(p, -80.0, fade * 0.5, true) if p.playing else null
	if tw:
		await tw.finished
	if stream == null or stream != _ambience_stream[layer]:   # đã đổi sang bài khác trong lúc chờ
		return
	p.stream = stream
	p.volume_db = -80.0
	p.play()
	_fade(p, volume_db, fade * 0.5)

# ======================= Hiệu ứng =======================

## Tiếng không vị trí (UI, thông báo). Kêu được cả khi game đang pause.
func play_ui(id: StringName) -> void:
	play_cue(_cue(id))

## Tiếng tại một điểm trong thế giới (nhỏ dần theo khoảng cách tới Player).
## Trả về player đang phát (null nếu bị chặn) để nơi gọi chỉnh pitch / âm lượng riêng.
func play_at(id: StringName, pos: Vector3, fallback: StringName = &"") -> AudioStreamPlayer3D:
	var cue := _cue(id)
	if cue == null and fallback != &"":
		cue = _cue(fallback)
	return play_cue_at(cue, pos)

## Tiếng bám theo một node đang di chuyển (lốc lá, ong vỗ cánh, đạn bay). Node bị xóa thì tiếng tắt.
func play_follow(id: StringName, target: Node3D) -> void:
	play_cue_follow(_cue(id), target)

## Tắt mọi tiếng đang phát của cue id (vd. skill bị ngắt giữa chừng), nhỏ dần trong fade giây.
func stop_sound(id: StringName, fade := 0.1) -> void:
	var cue := _cue(id)
	if cue == null:
		return
	for p in _playing_of(cue):
		_fade(p, -80.0, fade, true)

# ======================= Voice hội thoại =======================

## Phát voice hội thoại liên tục trong lúc chữ đang chạy:
## - Chọn điểm bắt đầu ngẫu nhiên trong clip (tránh lặp cứng đầu file) + biến thiên nhẹ cao độ.
## - Bật loop trên bản sao stream để câu dài hơn độ dài clip vẫn chạy mượt.
func play_dialog_voice(id: StringName, fade_in := 0.03) -> void:
	var cue := _cue(id)
	if cue == null or _dialog_voice == null:
		stop_dialog_voice(0.05)
		return
	var base_stream := cue.pick()
	if base_stream == null:
		stop_dialog_voice(0.05)
		return
	var stream := _get_looping_voice_stream(base_stream)
	var old_tw: Variant = _dialog_voice.get_meta(&"fade") if _dialog_voice.has_meta(&"fade") else null
	if old_tw is Tween and (old_tw as Tween).is_valid():
		(old_tw as Tween).kill()
	_dialog_voice.remove_meta(&"fade")
	_dialog_voice.stop()
	_dialog_voice.stream = stream
	_dialog_voice.bus = cue.bus
	_dialog_voice.pitch_scale = cue.pitch * (1.0 + randf_range(-cue.random_pitch, cue.random_pitch))
	var target_db := cue.volume_db + randf_range(-cue.random_volume_db, cue.random_volume_db)
	var length := stream.get_length()
	var start_pos := randf_range(0.0, maxf(0.0, length - 0.35)) if length > 0.5 else 0.0
	_dialog_voice.volume_db = -80.0 if fade_in > 0.0 else target_db
	_dialog_voice.play(start_pos)
	if fade_in > 0.0:
		_fade(_dialog_voice, target_db, fade_in)

func stop_dialog_voice(fade_out := 0.08) -> void:
	if _dialog_voice == null or not _dialog_voice.playing:
		return
	_fade(_dialog_voice, -80.0, fade_out, true)

func _get_looping_voice_stream(base_stream: AudioStream) -> AudioStream:
	if _dialog_voice_streams.has(base_stream):
		return _dialog_voice_streams[base_stream]
	var dup := base_stream.duplicate() as AudioStream
	if dup == null:
		return base_stream
	if dup is AudioStreamMP3:
		(dup as AudioStreamMP3).loop = true
	elif dup is AudioStreamOggVorbis:
		(dup as AudioStreamOggVorbis).loop = true
	elif dup is AudioStreamWAV:
		(dup as AudioStreamWAV).loop_mode = AudioStreamWAV.LOOP_FORWARD
	_dialog_voice_streams[base_stream] = dup
	return dup

func play_cue(cue: SoundCue) -> AudioStreamPlayer:
	if not _can_play(cue):
		return null
	var p := _take(_pool_2d) as AudioStreamPlayer
	p.stream = cue.pick()
	p.playback_type = MobileAudio.playback_type(p.stream)
	p.bus = cue.bus
	p.volume_db = cue.volume_db + randf_range(-cue.random_volume_db, cue.random_volume_db)
	p.pitch_scale = cue.pitch * (1.0 + randf_range(-cue.random_pitch, cue.random_pitch))
	_mark(p, cue)
	p.play(cue.start_time)
	return p

func play_cue_at(cue: SoundCue, pos: Vector3) -> AudioStreamPlayer3D:
	if not _can_play(cue):
		return null
	var p := _take(_pool_3d) as AudioStreamPlayer3D
	p.stream = cue.pick()
	p.playback_type = MobileAudio.playback_type(p.stream)
	p.bus = cue.bus
	p.volume_db = cue.volume_db + randf_range(-cue.random_volume_db, cue.random_volume_db)
	p.pitch_scale = cue.pitch * (1.0 + randf_range(-cue.random_pitch, cue.random_pitch))
	p.max_distance = cue.max_distance * DISTANCE_SCALE
	p.unit_size = cue.unit_size * DISTANCE_SCALE
	p.global_position = pos
	_mark(p, cue)
	p.play(cue.start_time)
	return p

func play_cue_follow(cue: SoundCue, target: Node3D) -> AudioStreamPlayer3D:
	if target == null or not is_instance_valid(target):
		return null
	var p := play_cue_at(cue, target.global_position)
	if p:
		p.set_meta(&"follow", target)
	return p

func _cue(id: StringName) -> SoundCue:
	return library.get_cue(id) if library and id != &"" else null

func _can_play(cue: SoundCue) -> bool:
	if cue == null or cue.streams.is_empty():
		return false
	var now := Time.get_ticks_msec() / 1000.0
	if now - float(_last_time.get(cue, -100.0)) < cue.min_interval:
		return false
	var same := _playing_of(cue)
	if same.size() >= cue.max_instances:
		if not cue.steal_oldest:
			return false
		_oldest(same).stop()      # đuôi tiếng cũ đã nhỏ, cắt ngay không nghe thấy
	_last_time[cue] = now
	return true

## Các player đang phát cue này (cả 2D và 3D).
func _playing_of(cue: SoundCue) -> Array[Node]:
	var out: Array[Node] = []
	for p in _pool_2d:
		if p.playing and p.has_meta(&"cue") and p.get_meta(&"cue") == cue:
			out.append(p)
	for p in _pool_3d:
		if p.playing and p.has_meta(&"cue") and p.get_meta(&"cue") == cue:
			out.append(p)
	return out

func _oldest(players: Array[Node]) -> Node:
	var oldest: Node = players[0]
	for p in players:
		if int(p.get_meta(&"t", 0)) < int(oldest.get_meta(&"t", 0)):
			oldest = p
	return oldest

## Lấy player rảnh; hết thì lấy cái đã phát lâu nhất.
func _take(pool: Array) -> Node:
	var oldest: Node = pool[0]
	for p in pool:
		if not p.playing:
			return p
		if int(p.get_meta(&"t", 0)) < int(oldest.get_meta(&"t", 0)):
			oldest = p
	oldest.stop()
	return oldest

func _mark(p: Node, cue: SoundCue) -> void:
	var tw: Variant = p.get_meta(&"fade") if p.has_meta(&"fade") else null  # player tái sử dụng khi đang fade tắt: bỏ tween cũ
	if tw is Tween and (tw as Tween).is_valid():
		(tw as Tween).kill()
	p.remove_meta(&"fade")
	p.remove_meta(&"follow")                   # player tái sử dụng: bỏ bám vật cũ
	p.set_meta(&"cue", cue)
	p.set_meta(&"t", Time.get_ticks_msec())

func _update_followers() -> void:
	for p in _pool_3d:
		if not p.playing or not p.has_meta(&"follow"):
			continue
		var t: Variant = p.get_meta(&"follow")
		if is_instance_valid(t) and t is Node3D and (t as Node3D).is_inside_tree():
			p.global_position = (t as Node3D).global_position
		else:
			p.stop()
			p.remove_meta(&"follow")

# ======================= Tai nghe 3D =======================

func _update_listener() -> void:
	if _player == null or not is_instance_valid(_player) or not _player.is_inside_tree():
		_player = get_tree().get_first_node_in_group(Constants.Groups.PLAYER) as Node3D
	var cam := get_viewport().get_camera_3d()
	if _player == null or cam == null:
		if _listener.is_current():
			_listener.clear_current()
		return
	_listener.global_transform = Transform3D(cam.global_basis, _player.global_position + Vector3.UP * LISTENER_HEIGHT)
	if not _listener.is_current():
		_listener.make_current()

# ======================= Hạ nhạc (ducking) =======================

## Hiệu ứng Amplify đặt trên bus Music: hạ nhạc mà không đụng âm lượng trong Cài đặt.
func _setup_duck() -> void:
	var idx := AudioServer.get_bus_index("Music")
	if idx < 0:
		return
	_duck_fx = AudioEffectAmplify.new()
	AudioServer.add_bus_effect(idx, _duck_fx, 0)
	_scene_fade_fx = AudioEffectAmplify.new()
	AudioServer.add_bus_effect(idx, _scene_fade_fx, 1)

## Hạ nhạc nền tạm thời mà không đổi / phát lại bài (vd. cảnh boss chuyển giai đoạn).
## db: mức hạ (-80 = gần như im), 0 = trả lại như cũ. Không ảnh hưởng hạ nhạc lúc pause / hội thoại.
func fade_music(db: float, time := 1.0) -> void:
	if _scene_fade_fx == null:
		return
	if _scene_fade_tween and _scene_fade_tween.is_valid():
		_scene_fade_tween.kill()
	_scene_fade_tween = create_tween()
	_scene_fade_tween.tween_method(func(v: float): _scene_fade_fx.volume_db = v,
			_scene_fade_fx.volume_db, clampf(db, -80.0, 0.0), maxf(time, 0.01))

func _duck(db: float) -> void:
	if _duck_fx == null:
		return
	if _duck_tween and _duck_tween.is_valid():
		_duck_tween.kill()
	_duck_tween = create_tween()
	_duck_tween.tween_method(func(v: float): _duck_fx.volume_db = v, _duck_fx.volume_db, db, DUCK_TIME)

# ======================= Nghe EventBus =======================

func _on_game_state_changed(_old: Constants.GameState, new_state: Constants.GameState) -> void:
	match new_state:
		Constants.GameState.PAUSED, Constants.GameState.MENU:
			_duck(DUCK_PAUSED)
		Constants.GameState.DIALOGUE:
			_duck(DUCK_DIALOGUE)
		_:
			_duck(0.0)

func _on_boss_started(boss: Node) -> void:
	var d: Variant = boss.get("data")
	if d is EnemyData and (d as EnemyData).boss_music:
		push_music(StringName("boss_%d" % boss.get_instance_id()), (d as EnemyData).boss_music)

func _on_boss_ended(boss: Node) -> void:
	pop_music(StringName("boss_%d" % boss.get_instance_id()))

func _on_damage_dealt(target: Node, result: DamageResult) -> void:
	if result == null or result.packet == null or result.amount <= 0.0 or not (target is Node3D):
		return
	var packet := result.packet
	var pos := (target as Node3D).global_position
	if packet.tags.has(&"dot"):
		play_at(&"hit_dot", pos)
	elif target.is_in_group(Constants.Groups.PLAYER):
		play_at(&"player_hurt", pos)
	elif packet.is_reaction:
		play_at(&"hit_reaction", pos, &"hit")
	else:
		play_at(HIT_BY_ELEMENT.get(packet.element, &"hit"), pos, &"hit")

func _on_entity_died(entity: Node, _killer: Node) -> void:
	if not (entity is Node3D):
		return
	if entity.is_in_group(Constants.Groups.PLAYER):
		play_ui(&"player_death")
		return
	var d: Variant = entity.get("data")
	var id: StringName = StringName("enemy_death_%s" % (d as EnemyData).id) if d is EnemyData else &""
	play_at(id, (entity as Node3D).global_position, &"enemy_death")

## Tiếng ra skill: thêm cue tên đúng id skill (vd. "HOA-03") vào SoundLibrary là tự kêu.
func _on_skill_cast(caster: Node, skill_id: StringName) -> void:
	if caster is Node3D:
		play_at(skill_id, (caster as Node3D).global_position)

# ======================= Nội bộ =======================

func _fade(p: Node, to_db: float, time: float, stop_after := false) -> Tween:
	var old: Variant = p.get_meta(&"fade") if p.has_meta(&"fade") else null
	if old is Tween and (old as Tween).is_valid():
		(old as Tween).kill()
	if time <= 0.0:
		p.set("volume_db", to_db)
		if stop_after:
			p.call("stop")
		return null
	var tw := create_tween()
	tw.tween_property(p, "volume_linear", db_to_linear(to_db), time).set_trans(Tween.TRANS_SINE)
	if stop_after:
		tw.tween_callback(Callable(p, "stop"))
	p.set_meta(&"fade", tw)
	return tw
