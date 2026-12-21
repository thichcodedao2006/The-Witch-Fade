extends Node3D

## Map test Sói rừng: 1 bầy 3 con + 1 Sói Rễ Cây đầu đàn (tím) (EnemyGroup, shared_aggro) + 1 con lẻ + bục cao để thử chặn rơi mép.
## F1: hồi lại cả bầy (đủ con, đầy máu, về chỗ cũ) · F2: thêm 1 con sói cạnh bầy · F9: hồi đầy máu người chơi.

const WOLF_SCENE := preload("res://scenes/enemy/moc/wolf.tscn")

@export var pack: EnemyGroup
@export var player: Node3D
@export var help_label: Label

func _ready() -> void:
	if help_label:
		help_label.text = "Sói rừng + đầu đàn tím\nF1  Hồi lại cả bầy\nF2  Thêm 1 con sói\nF9  Hồi máu người chơi\n" \
			+ "Thử: lại gần bầy (tru → cả bầy lao vào), đứng xa 4–7 m (vồ), đứng sát (cắn 2 cú rồi lùi)"

func _unhandled_input(event: InputEvent) -> void:
	if not OS.is_debug_build():                 # bản phát hành: tắt phím debug
		return
	if not (event is InputEventKey) or not event.pressed or event.echo:
		return
	match (event as InputEventKey).keycode:
		KEY_F1:
			if is_instance_valid(pack):
				pack.reset_group()
		KEY_F2:
			if is_instance_valid(pack):
				var w := WOLF_SCENE.instantiate() as Node3D
				pack.add_child(w)
				w.global_position = pack.global_position + Vector3(randf_range(-2, 2), 0.3, randf_range(-2, 2))
		KEY_F9:
			if player:
				var hp := player.get_node_or_null(^"HealthComponent") as HealthComponent
				if hp:
					hp.reset()
