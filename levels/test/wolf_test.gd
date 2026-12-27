extends Node3D

## Map test Sói rừng: 1 bầy 3 con + 1 Sói Rễ Cây đầu đàn (tím) (EnemyGroup, shared_aggro) + 1 con lẻ + bục cao để thử chặn rơi mép.
## Bên trái chỗ xuất phát: bầy 3 Bọ cạp ba nọc, xa tầm phát hiện của sói. F3: hồi lại bọ cạp · F4: hạ máu 1 con để cả bầy nổi điên.
## F1: hồi lại cả bầy (đủ con, đầy máu, về chỗ cũ) · F2: thêm 1 con sói cạnh bầy · F9: hồi đầy máu người chơi.

const WOLF_SCENE := preload("res://scenes/enemy/moc/wolf.tscn")

@export var pack: EnemyGroup
## Bọ cạp ba nọc, đứng riêng bên trái chỗ xuất phát.
@export var scorpions: EnemyGroup
@export var player: Node3D
@export var help_label: Label

func _ready() -> void:
	if help_label:
		help_label.text = "Sói rừng + đầu đàn tím\nF1  Hồi lại cả bầy\nF2  Thêm 1 con sói\nF3  Hồi lại bọ cạp\nF4  Một con bọ cạp còn 39% máu (cả bầy nổi điên)\nF9  Hồi máu người chơi\n" \
			+ "Thử: lại gần bầy (tru → cả bầy lao vào), đứng xa 4–7 m (vồ), đứng sát (cắn 2 cú rồi lùi)\n" \
			+ "Bọ cạp ở bên trái: đứng sát để nó kẹp 2 càng, hoặc gắp giữ → chích độc. Né lúc nó khựng lại gồng\n" \
			+ "Đứng xa: một con phóng độc vào vòng tím dưới chân, dính thì cả bầy lần lượt húc càng"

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
		KEY_F3:
			if is_instance_valid(scorpions):
				scorpions.reset_group()
		KEY_F4:
			var s := get_tree().get_first_node_in_group(Scorpion.PACK_GROUP) as Scorpion
			if s and s.health.get_ratio() > 0.39:
				s.health.take_damage(s.health.current - s.health.max_health * 0.39)
		KEY_F9:
			if player:
				var hp := player.get_node_or_null(^"HealthComponent") as HealthComponent
				if hp:
					hp.reset()
