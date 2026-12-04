## Thanh máu boss (trên giữa): tên, máu có thanh trễ, vạch giai đoạn, thanh giáp.
extends Control
class_name TWFBossBar

const MARKER := preload("res://assets/ui/Man_01_HUD/06_KeDich_Boss/BB_Phase.png")
@onready var name_label: Label = $Name
@onready var hp: TWFBar = $HP
@onready var armor: TextureProgressBar = $Armor/Fill
@onready var markers: Control = $HP/Markers

## phases: các ngưỡng % (vd [70, 30])
func show_boss(boss_name: String, phases: Array = []) -> void:
	name_label.text = boss_name
	for c in markers.get_children(): c.queue_free()
	for p in phases:
		var m := TextureRect.new()
		m.texture = MARKER
		m.mouse_filter = Control.MOUSE_FILTER_IGNORE
		m.position = Vector2(markers.size.x * p / 100.0 - MARKER.get_width() * 0.5, -6)
		markers.add_child(m)
	visible = true

func set_hp(cur: float, max_value: float) -> void:
	hp.set_value(cur, max_value)

func set_armor(percent: float) -> void:
	armor.value = percent
