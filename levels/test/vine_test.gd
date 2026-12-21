extends Node3D

## Map test Dây leo ký sinh: 3 dây leo phục kích lẻ (Vines) + 1 cụm dây leo kèm 1 con sói (Combo, shared_aggro).
## F1: hồi lại tất cả (đủ con, đầy máu, ẩn lại) · F2: thêm 1 con sói cạnh cụm Combo · F9: hồi đầy máu người chơi.

const WOLF_SCENE := preload("res://scenes/enemy/moc/wolf.tscn")

@export var groups: Array[EnemyGroup] = []
@export var combo: EnemyGroup
@export var player: Node3D
@export var help_label: Label

func _ready() -> void:
	if help_label:
		help_label.text = "Dây leo ký sinh\nF1  Hồi lại tất cả\nF2  Thêm 1 con sói vào cụm Combo\nF9  Hồi máu người chơi\n" \
			+ "Thử: đi lại gần (~5 m) để nó trồi lên, đứng sát (quất), đứng 3–7 m (vòng quấn chân: né ra khỏi vòng),\n" \
			+ "chạy xa > 8 m khoảng 2 s (thu về ẩn lại), đánh lúc nó đang ẩn (trồi lên ngay)"

func _unhandled_input(event: InputEvent) -> void:
	if not OS.is_debug_build():                 # bản phát hành: tắt phím debug
		return
	if not (event is InputEventKey) or not event.pressed or event.echo:
		return
	match (event as InputEventKey).keycode:
		KEY_F1:
			for g in groups:
				if is_instance_valid(g):
					g.reset_group()
		KEY_F2:
			if is_instance_valid(combo):
				var w := WOLF_SCENE.instantiate() as Node3D
				combo.add_child(w)
				w.global_position = combo.global_position + Vector3(randf_range(-2, 2), 0.3, randf_range(2, 4))
		KEY_F9:
			if player:
				var hp := player.get_node_or_null(^"HealthComponent") as HealthComponent
				if hp:
					hp.reset()
