## Vùng đổi nhạc trong map (làng, thành, hang). Player vào → phát music; ra → về nhạc khu.
## Nhớ đặt collision_mask trùng layer của Player.
class_name MusicZone
extends Area3D

@export var music: AudioStream
@export_range(-30.0, 6.0) var volume_db := 0.0
@export var fade_time := 2.0

func _ready() -> void:
	body_entered.connect(_on_enter)
	body_exited.connect(_on_exit)

func _on_enter(body: Node3D) -> void:
	if body.is_in_group(Constants.Groups.PLAYER):
		AudioManager.push_music(_key(), music, volume_db, fade_time)

func _on_exit(body: Node3D) -> void:
	if body.is_in_group(Constants.Groups.PLAYER):
		AudioManager.pop_music(_key(), fade_time)

func _exit_tree() -> void:
	AudioManager.pop_music(_key(), 0.5)        # đổi khu khi đang đứng trong vùng

func _key() -> StringName:
	return StringName("zone_%d" % get_instance_id())
