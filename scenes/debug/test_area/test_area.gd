# res://debug/skill_arena.gd
extends Node3D

@onready var player: Node3D = $Player

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_F1: _hit_all(32.0, Constants.Element.HOA, "Tàn Lửa")
			KEY_F2: _hit_all(40.0, Constants.Element.MOC, "Rễ Trói")

func _hit_all(power: float, element: Constants.Element, label: String) -> void:
	print("--- %s (Power %.0f, %s) ---" % [label, power, Constants.Element.keys()[element]])
	for dummy in get_tree().get_nodes_in_group("enemy"):
		var p := DamagePacket.new()
		p.source = player
		p.power = power
		p.element = element
		p.hit_position = dummy.global_position
		dummy.get_node("HurtArea3D").receive_hit(p)
