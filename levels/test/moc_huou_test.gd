extends Node3D

## Map trống thử chiêu boss Mộc Hươu.
## F1–F6: tung chiêu theo thứ tự trong EnemyData (Quét Gạc Lá, Lá Phi Đao, Hạt Ký Sinh, Bom Hạt,
## Tia Thái Dương, Bào Tử Ngủ) · Shift+F1…F8 (hoặc F11/F12): chiêu GĐ2 theo thứ tự (Giậm Rễ Gai, Súng Máy Hạt, Lá Hồi Chuyển…) ·
## Ctrl+F1…F10: chiêu GĐ3 (attacks[14…]: Húc + giậm Hắc Tinh, Súng Máy Hạt Đôi…) · Ctrl+F12: bị động Lõi Hắc Tinh · F7: bật / tắt AI boss · F8: hồi đầy máu boss · F9: hồi đầy người chơi.

@export var boss: WoodStag
@export var player: Node3D
@export var help_label: Label

func _ready() -> void:
	_update_help()

func _unhandled_input(event: InputEvent) -> void:
	if not OS.is_debug_build():                 # bản phát hành: tắt phím debug
		return
	if not (event is InputEventKey) or not event.pressed or event.echo:
		return
	var k := (event as InputEventKey).keycode
	if (event as InputEventKey).ctrl_pressed and k == KEY_F12:
		if is_instance_valid(boss):
			boss.debug_core(player)
	elif (event as InputEventKey).ctrl_pressed and k >= KEY_F1 and k <= KEY_F11:
		if is_instance_valid(boss):
			boss.debug_cast(14 + k - KEY_F1, player)
	elif (event as InputEventKey).shift_pressed and k == KEY_F9:
		if is_instance_valid(boss):
			boss.debug_creep(player)
	elif (event as InputEventKey).shift_pressed and k >= KEY_F1 and k <= KEY_F8:
		if is_instance_valid(boss):
			boss.debug_cast(6 + k - KEY_F1, player)
	elif k >= KEY_F1 and k <= KEY_F6:
		if is_instance_valid(boss):
			boss.debug_cast(k - KEY_F1, player)
	elif k >= KEY_F11 and k <= KEY_F12:
		if is_instance_valid(boss):
			boss.debug_cast(6 + k - KEY_F11, player)
	elif k == KEY_F7 and is_instance_valid(boss):
		boss.ai_paused = not boss.ai_paused
		_update_help()
	elif k == KEY_F8 and is_instance_valid(boss) and boss.health:
		boss.debug_reset_phase()
		boss.health.reset()
	elif k == KEY_F10 and is_instance_valid(boss) and boss.health:
		boss.debug_drop_to_next_phase()
	elif k == KEY_F9 and player:
		var hp := player.get_node_or_null(^"HealthComponent") as HealthComponent
		if hp:
			hp.reset()
		var mana := player.get_node_or_null(^"ManaComponent") as ManaComponent
		if mana:
			mana.restore(mana.max_mana)

func _update_help() -> void:
	if help_label == null:
		return
	var names: PackedStringArray = []
	if is_instance_valid(boss) and boss.data:
		for i in mini(boss.data.attacks.size(), 6):
			var a := boss.data.attacks[i]
			names.append("F%d  %s" % [i + 1, a.skill.display_name if a and a.skill else "?"])
		for i in range(6, mini(boss.data.attacks.size(), 14)):
			var a := boss.data.attacks[i]
			names.append("Shift+F%d  %s (GĐ2)" % [i - 5, a.skill.display_name if a and a.skill else "?"])
		for i in range(14, boss.data.attacks.size()):
			var a := boss.data.attacks[i]
			names.append("Ctrl+F%d  %s (GĐ3)" % [i - 13, a.skill.display_name if a and a.skill else "?"])
	names.append("Shift+F9  Bị động Rễ lan (GĐ2 tự chạy mỗi 4 s khi bật AI)")
	names.append("Ctrl+F12  Bị động Lõi Hắc Tinh (GĐ3 tự chạy mỗi 3,5 s khi bật AI)")
	names.append("F7  AI boss: %s" % ("TẮT" if is_instance_valid(boss) and boss.ai_paused else "BẬT"))
	names.append("F8  Hồi máu boss (về GĐ1) · F9  Hồi máu người chơi")
	names.append("F10  Trừ máu boss xuống dưới mốc GĐ kế tiếp (xem cảnh chuyển GĐ)")
	help_label.text = "\n".join(names)
