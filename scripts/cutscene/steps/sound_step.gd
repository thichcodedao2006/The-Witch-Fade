class_name SoundStep
extends CutsceneStep

## Âm thanh trong cutscene gameplay (đi qua AudioManager / SoundLibrary):
## - SFX: phát cue sound_id (2D; gán `at` thì phát 3D tại node đó).
## - MUSIC_FADE_OUT: nhạc khu nhỏ dần rồi tắt. restore_on_end = true → tự bật lại khi cutscene chứa
##   bước này kết thúc (kể cả khi bị bỏ qua) hoặc khi rời map.
## - MUSIC_RESTORE: bật lại nhạc khu sớm hơn (không chờ hết cutscene).
enum Kind { SFX, MUSIC_FADE_OUT, MUSIC_RESTORE }

@export var kind := Kind.SFX
## SFX: id trong SoundLibrary.
@export var sound_id: StringName
## SFX: phát 3D tại node này (để trống = 2D, nghe rõ như nhau ở mọi chỗ).
@export var at: Node3D
## Phát trễ (giây). Bước sau vẫn chạy ngay, trừ khi wait.
@export var delay := 0.0
## SFX: chờ phát xong mới qua bước kế.
@export var wait := false
## SFX: tắt dần tiếng này khi cutscene kết thúc (tiếng dài, tránh kêu lấn sang gameplay).
@export var stop_on_end := false
## Nhỏ dần / to dần (giây).
@export var fade := 2.0
@export_group("Nhạc")
## MUSIC_FADE_OUT: bật lại nhạc khu khi cutscene kết thúc.
@export var restore_on_end := true
@export var restore_fade := 2.0

var _music_key: StringName


func run() -> void:
	if delay > 0.0:
		if wait:
			await get_tree().create_timer(delay, false).timeout
		else:
			get_tree().create_timer(delay, false).timeout.connect(_play)
			return
	await _play()


func _play() -> void:
	if not is_inside_tree():
		return
	match kind:
		Kind.SFX:
			await _play_sfx()
		Kind.MUSIC_FADE_OUT:
			AudioManager.push_music(_key(), null, 0.0, fade)
			if restore_on_end:
				_on_cutscene_end(func() -> void: _restore_music(restore_fade))
		Kind.MUSIC_RESTORE:
			_restore_music(fade)


func _play_sfx() -> void:
	if sound_id == &"" or skipped:
		return
	var p: Node = null
	if at and is_instance_valid(at):
		p = AudioManager.play_at(sound_id, at.global_position)
	else:
		var cue: SoundCue = AudioManager.library.get_cue(sound_id) if AudioManager.library else null
		p = AudioManager.play_cue(cue)
	if p == null:
		push_warning("%s: không phát được '%s' (chưa có trong SoundLibrary?)" % [name, sound_id])
		return
	if stop_on_end:
		_on_cutscene_end(func() -> void: AudioManager.stop_sound(sound_id, 0.6))
	if wait and p.has_signal(&"finished"):
		await p.finished


## Khóa nhạc dùng chung cho cả cutscene: MUSIC_RESTORE gỡ đúng cái MUSIC_FADE_OUT đã đặt.
func _key() -> StringName:
	if _music_key == &"":
		var owner_id := get_parent().get_instance_id() if get_parent() else get_instance_id()
		_music_key = StringName("cutscene_music_%d" % owner_id)
	return _music_key


func _restore_music(fade_time: float) -> void:
	AudioManager.pop_music(_key(), fade_time)


## Gọi callback khi đúng cutscene chứa bước này kết thúc (bỏ qua các cutscene khác).
func _on_cutscene_end(callback: Callable) -> void:
	var cutscene := get_parent()
	while is_inside_tree():
		var c: Node = await EventBus.cutscene_ended
		if c == cutscene:
			callback.call()
			return


## Rời map giữa chừng: không để nhạc khu bị tắt mãi.
func _exit_tree() -> void:
	if kind == Kind.MUSIC_FADE_OUT and _music_key != &"":
		AudioManager.pop_music(_music_key, 0.5)
