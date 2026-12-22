extends Node3D

@onready var player: Node3D = $Player

func _unhandled_input(event: InputEvent) -> void:
	if not OS.is_debug_build():                 # bản phát hành: tắt phím debug
		return
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_F1: _hit_all(32.0, Constants.Element.HOA, "Tàn Lửa")
			KEY_F2: _hit_all(40.0, Constants.Element.MOC, "Rễ Trói")
			KEY_F3: _toggle_skill_level()
			KEY_F4: _refill()

var _test_level := 1

## F3: đổi mọi skill của player giữa Lv1 và Lv2 (qua API thường của SkillCaster).
func _toggle_skill_level() -> void:
	var caster: SkillCaster = player.get_node_or_null("SkillCaster")
	if caster == null:
		return
	_test_level = 2 if _test_level == 1 else 1
	for entry in caster.get_bar_entries():
		if entry.data:
			caster.set_level(entry.data.id, _test_level)
	print("--- Skill Mộc: Lv%d ---" % _test_level)

## F4: hồi đầy Mana.
func _refill() -> void:
	var mana: ManaComponent = player.get_node_or_null("ManaComponent")
	if mana:
		mana.restore(mana.max_mana)
	print("--- Hồi Mana ---")

func _hit_all(power: float, element: Constants.Element, label: String) -> void:
	print("--- %s (Power %.0f, %s) ---" % [label, power, Constants.Element.keys()[element]])
	for dummy in get_tree().get_nodes_in_group("enemy"):
		var p := DamagePacket.new()
		p.source = player
		p.power = power
		p.element = element
		p.hit_position = dummy.global_position
		var hurt := dummy.get_node_or_null("Direction/HurtArea3D") as HurtArea3D
		if hurt:
			hurt.receive_hit(p)
