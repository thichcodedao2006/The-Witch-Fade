## Nhạc + âm môi trường của khu. Thêm node này vào wood.tscn, beehive_interior.tscn…
## Cùng bài với khu trước thì nhạc phát tiếp, không chạy lại từ đầu.
class_name AreaAudio
extends Node

@export var music: AudioStream
@export_range(-30.0, 6.0) var music_volume_db := 0.0
@export var ambience: AudioStream
@export_range(-30.0, 6.0) var ambience_volume_db := -6.0
## Lớp âm môi trường thứ 2, phát chồng lên lớp trên (vd. côn trùng + chim hót).
@export var ambience_2: AudioStream
@export_range(-30.0, 6.0) var ambience_2_volume_db := -6.0
@export var fade_time := 1.5

func _ready() -> void:
	AudioManager.set_area_music(music, music_volume_db, fade_time)
	AudioManager.set_ambience(ambience, ambience_volume_db, fade_time, 0)
	AudioManager.set_ambience(ambience_2, ambience_2_volume_db, fade_time, 1)
